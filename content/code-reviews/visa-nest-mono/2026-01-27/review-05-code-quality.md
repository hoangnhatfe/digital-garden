# 🔍 Code Review: Code Quality

**Project:** visa-nest-mono  
**Date:** 2025-01-27  
**Reviewer:** Claude (Deep Review Mode)

---

## 📋 Executive Summary

Codebase có architecture tốt (Nx monorepo, NestJS modules) nhưng có nhiều issues về type safety, code duplication, và thiếu tests.

---

## 1. TypeScript Type Safety Issues

### 🔴 Critical: `any` Usage Inventory

| File | Line | Code | Impact |
|------|------|------|--------|
| visa-application.resolver.ts | 84-100 | `travelers: any` | No validation |
| visa-application.resolver.ts | 150 | `@CurrentUser() user?: any` | No type checking |
| visa-application.service.ts | 140 | `application: any` | Type assertions |
| visa-application.service.ts | 299 | `doc: any` | Runtime errors possible |
| payment.resolver.ts | 40 | `metadata?: Record<string, string>` | OK |
| post.service.ts | 64 | `tags?: string \| { set: string[] } \| Record<string, any>` | Mixed types |
| post.service.ts | 271 | `const data: any = {}` | Lost type safety |
| auth.service.ts | 31 | `const body: any = {}` | Better Auth types available |
| base.service.ts | 85 | `const result = await model.update(...)` | Inferred any |

**Total `any` count:** ~50+ occurrences

### Code Examples with Issues

```typescript
// visa-application.resolver.ts
@Args('travelers', { type: () => GraphQLJSON, nullable: true }) travelers: any,
@Args('contactInfo', { type: () => GraphQLJSON }) contactInfo: any,
// ⚠️ GraphQLJSON loses all type information

// Suggestion
@Args('travelers', { type: () => [TravelerInput] }) travelers: TravelerInput[],
@Args('contactInfo', { type: () => ContactInfoInput }) contactInfo: ContactInfoInput,
```

```typescript
// visa-application.service.ts Line 299
for (const doc of traveler.documents) {
  if (doc.mediaId) {  // ⚠️ doc is any, no IDE help
    await this.prisma.applicationDocument.create({
      data: {
        documentType: doc.documentType || 'unknown',  // Fallback = bug hiding
      }
    });
  }
}

// Suggestion
interface TravelerDocument {
  mediaId: string;
  documentType: string;
  documentName?: string;
  description?: string;
  isRequired?: boolean;
  status?: string;
}

for (const doc of traveler.documents as TravelerDocument[]) {
  if (doc.mediaId) {
    await this.prisma.applicationDocument.create({...});
  }
}
```

### 🟡 Warning: Type Assertions

```typescript
// Multiple files
const isStaff = [Role.ADMIN as string, Role.SUPER_ADMIN as string].includes(userRole as string);
// ⚠️ Double assertion, Prisma enums work without casting

// Better
const STAFF_ROLES: Role[] = [Role.ADMIN, Role.SUPER_ADMIN, Role.MODERATOR];
const isStaff = STAFF_ROLES.includes(userRole);
```

```typescript
// post.service.ts
return this.transformResult(result) as any;
// ⚠️ Returning as any defeats type system

// Better: Fix return type properly
return this.transformResult(result) as Post;
```

---

## 2. Code Duplication

### 🟡 Warning: Status Transition Logic Duplicated

**Location 1:** `visa-application.service.ts` (Line 80-97)
**Location 2:** `application-workflow.service.ts` (Line 21-37)

```typescript
// visa-application.service.ts
private validateStatusTransition(from: ApplicationStatus, to: ApplicationStatus): void {
  const validTransitions: Record<ApplicationStatus, ApplicationStatus[]> = {
    [ApplicationStatus.DRAFT]: [ApplicationStatus.SUBMITTED, ApplicationStatus.CANCELLED],
    [ApplicationStatus.SUBMITTED]: [ApplicationStatus.UNDER_REVIEW, ApplicationStatus.CANCELLED],
    // ... exact same mapping
  };
}

// application-workflow.service.ts
private readonly validTransitions: Record<ApplicationStatus, ApplicationStatus[]> = {
  [ApplicationStatus.DRAFT]: [ApplicationStatus.SUBMITTED, ApplicationStatus.CANCELLED],
  [ApplicationStatus.SUBMITTED]: [ApplicationStatus.UNDER_REVIEW, ApplicationStatus.CANCELLED],
  // ... exact same mapping
};
```

**Suggestion:**
```typescript
// workflow.constants.ts
export const APPLICATION_STATUS_TRANSITIONS: Record<ApplicationStatus, ApplicationStatus[]> = {
  [ApplicationStatus.DRAFT]: [ApplicationStatus.SUBMITTED, ApplicationStatus.CANCELLED],
  [ApplicationStatus.SUBMITTED]: [ApplicationStatus.UNDER_REVIEW, ApplicationStatus.CANCELLED],
  [ApplicationStatus.UNDER_REVIEW]: [
    ApplicationStatus.DOCUMENTS_REQUIRED,
    ApplicationStatus.PROCESSING,
    ApplicationStatus.REJECTED,
    ApplicationStatus.CANCELLED,
  ],
  // ... rest
};

export function isValidStatusTransition(from: ApplicationStatus, to: ApplicationStatus): boolean {
  return APPLICATION_STATUS_TRANSITIONS[from]?.includes(to) ?? false;
}
```

### 🟡 Warning: Permission Check Duplicated

**Appears in:**
- `visa-application.service.ts` (Line 100-107)
- `application-document.service.ts` (Line 36-48)

```typescript
// Both files have similar code
const isOwner = application.userId === userId;
const isStaff = [Role.ADMIN as string, Role.SUPER_ADMIN as string, Role.MODERATOR as string].includes(userRole as string);

if (!isOwner && !isStaff) {
  throw new ForbiddenException('...');
}
```

**Suggestion:** Extract to utility:
```typescript
// auth.utils.ts
export const STAFF_ROLES: Role[] = [Role.ADMIN, Role.SUPER_ADMIN, Role.MODERATOR];

export function isStaffRole(role: Role): boolean {
  return STAFF_ROLES.includes(role);
}

export function checkResourceAccess(
  resourceOwnerId: string,
  userId: string,
  userRole: Role,
  options?: { allowStaff?: boolean }
): void {
  const isOwner = resourceOwnerId === userId;
  const canAccess = isOwner || (options?.allowStaff && isStaffRole(userRole));
  
  if (!canAccess) {
    throw new ForbiddenException('You do not have permission to access this resource');
  }
}

// Usage
checkResourceAccess(application.userId, userId, userRole, { allowStaff: true });
```

### 🟡 Warning: Similar Query Patterns

**Multiple services have:**
```typescript
async findManyWithPagination(where, pagination) {
  const { page = 1, pageSize = 50, orderBy = 'createdAt', orderDir = 'desc' } = pagination || {};
  const skip = (page - 1) * pageSize;
  // ... similar logic
}
```

**Good news:** BaseService already has `findManyWithPagination()` - make sure all services use it!

---

## 3. Naming Conventions

### 🟡 Warning: Inconsistent Method Naming

```typescript
// VisaApplicationService
async createApplication()     // verb + noun
async findById()              // verb + preposition
async findByUser()            // verb + preposition
async submitApplication()     // verb + noun

// PostService
async createPost()            // verb + noun
async findByTitle()           // verb + preposition
async togglePublished()       // verb + adjective
async deleteForResolver()     // verb + preposition + noun (why "ForResolver"?)
```

**Suggestion - Standardize:**
```typescript
// Pattern: verbSubject or verb (when subject is obvious from class name)
class VisaApplicationService {
  async create()              // Subject = VisaApplication
  async findById()
  async findByUserId()        // More explicit than findByUser
  async submit()
  async updateStatus()
  async delete()              // or softDelete()
}

class PostService {
  async create()
  async findById()
  async findBySlug()
  async update()
  async delete()
  async publish()
  async unpublish()
}
```

### 🟡 Warning: Inconsistent File Naming

```
libs/shared-service/src/lib/
├── visa-application/
│   ├── visa-application.service.ts        ✅ kebab-case + suffix
│   ├── application-workflow.service.ts    ❓ Different prefix!
│   └── application-document.service.ts    ❓ Different prefix!
```

**Suggestion:** Consistent naming within module:
```
libs/shared-service/src/lib/visa-application/
├── visa-application.service.ts
├── visa-application-workflow.service.ts   # Add "visa-" prefix
├── visa-application-document.service.ts   # Add "visa-" prefix
└── visa-application.types.ts
```

### 🟢 Info: Good Practices

- All services have `.service.ts` suffix ✅
- All resolvers have `.resolver.ts` suffix ✅
- All modules have `.module.ts` suffix ✅
- Kebab-case for file names ✅

---

## 4. File Organization

### 🟢 Info: Good Monorepo Structure

```
visa-nest-mono/
├── apps/
│   ├── backend/         # NestJS API
│   ├── frontend/        # Next.js public site
│   └── portal/          # Next.js admin portal
└── libs/
    ├── shared-model/    # Prisma generated types
    ├── shared-service/  # Business logic
    ├── shared-graphql/  # GraphQL operations
    └── prisma-schema/   # Prisma schema
```

**Good:** Clear separation of concerns.

### 🟡 Warning: Resolver Logic Leakage

```typescript
// visa-application.resolver.ts
@Mutation(() => VisaApplication)
async updateVisaApplication(...) {
  // ⚠️ Business logic in resolver!
  const updateData: any = {};
  if (numberOfTravelers !== undefined) updateData.numberOfTravelers = numberOfTravelers;
  if (travelers !== undefined) updateData.travelers = travelers;
  // ... 14 more conditionals
  
  return this.visaApplicationService.updateApplication(id, user.id, user.role, updateData);
}
```

**Issue:** Data transformation should be in service or DTO.

**Suggestion:**
```typescript
// visa-application.dto.ts
@InputType()
export class UpdateVisaApplicationInput {
  @Field({ nullable: true })
  numberOfTravelers?: number;
  
  // ... other fields
  
  toServiceData(): Partial<VisaApplicationUpdateData> {
    const data: Partial<VisaApplicationUpdateData> = {};
    if (this.numberOfTravelers !== undefined) data.numberOfTravelers = this.numberOfTravelers;
    // ... other mappings
    return data;
  }
}

// visa-application.resolver.ts
@Mutation(() => VisaApplication)
async updateVisaApplication(
  @Args('id') id: string,
  @Args('input') input: UpdateVisaApplicationInput,
  @CurrentUser() user: AuthenticatedUser,
) {
  return this.visaApplicationService.updateApplication(
    id, 
    user.id, 
    user.role, 
    input.toServiceData()
  );
}
```

---

## 5. Missing Tests

### 🔴 Critical: No Test Files Found

```bash
$ find libs/shared-service -name "*.spec.ts" -o -name "*.test.ts"
# (no results)
```

**Missing tests for critical business logic:**
- ❌ VisaApplicationService
- ❌ PaymentService
- ❌ ApplicationWorkflowService
- ❌ AuthService

### Required Test Coverage

```typescript
// visa-application.service.spec.ts (suggested)
describe('VisaApplicationService', () => {
  describe('generateApplicationNumber', () => {
    it('should generate unique application numbers');
    it('should handle concurrent requests');
    it('should reset counter for new year');
  });
  
  describe('validatePassportExpiry', () => {
    it('should accept passport valid for 6+ months');
    it('should reject passport expiring within 6 months');
  });
  
  describe('validateStatusTransition', () => {
    it('should allow DRAFT -> SUBMITTED');
    it('should reject COMPLETED -> DRAFT');
    it('should allow any status -> CANCELLED');
  });
  
  describe('createApplication', () => {
    it('should create application with valid data');
    it('should create status history');
    it('should calculate pricing correctly');
    it('should apply group discount for 5+ travelers');
  });
});

// payment.service.spec.ts (suggested)
describe('PaymentService', () => {
  describe('createPayment', () => {
    it('should create Stripe payment intent');
    it('should handle PayPal checkout');
    it('should throw for unavailable provider');
  });
  
  describe('webhook handling', () => {
    it('should verify Stripe signature');
    it('should update transaction status on success');
    it('should handle refund events');
  });
});
```

---

## 6. Documentation Gaps

### 🟡 Warning: Missing JSDoc for Public APIs

```typescript
// Many methods lack documentation
async createApplication(userId: string, data: {...}): Promise<VisaApplication> {
  // What does this method do?
  // What are valid inputs?
  // What errors can it throw?
}
```

**Suggestion:**
```typescript
/**
 * Create a new visa application
 * 
 * @param userId - ID of the user creating the application
 * @param data - Application data including travelers, contact info, etc.
 * @returns The created application with service and user info included
 * 
 * @throws NotFoundException - If service doesn't exist
 * @throws BadRequestException - If passport expires within 6 months of arrival
 * 
 * @example
 * ```typescript
 * const app = await service.createApplication('user-123', {
 *   serviceId: 'service-456',
 *   travelers: [...],
 *   email: 'test@example.com',
 *   // ...
 * });
 * ```
 */
async createApplication(userId: string, data: CreateApplicationInput): Promise<VisaApplication> {
  // ...
}
```

### 🟡 Warning: Missing README in libs

```
libs/shared-service/
├── src/
├── package.json
├── tsconfig.json
└── (no README.md!)
```

**Suggestion:** Add README to each lib explaining:
- Purpose of the library
- How to use it
- Main exports
- Dependencies

---

## 7. Error Handling Patterns

### 🟡 Warning: Inconsistent Error Types

```typescript
// Different error types used for same situations

// visa-application.service.ts
throw new NotFoundException('Application not found');

// post.service.ts
throw new ServiceError('Post not found', ErrorCode.NOT_FOUND);

// auth.service.ts
throw new Error('User not found');  // ⚠️ Generic Error!
```

**Suggestion:** Standardize on ServiceError or NestJS exceptions:
```typescript
// Option 1: Always use ServiceError (custom)
throw new ServiceError('Application not found', ErrorCode.NOT_FOUND);

// Option 2: Always use NestJS exceptions
throw new NotFoundException('Application not found');

// Pick one and stick with it!
```

### 🟡 Warning: Missing Error Codes

```typescript
// ServiceError has codes but they're not always used consistently
export enum ErrorCode {
  DATABASE_ERROR = 'DATABASE_ERROR',
  VALIDATION_ERROR = 'VALIDATION_ERROR',
  NOT_FOUND = 'NOT_FOUND',
  // ... etc
}

// But then:
throw new BadRequestException('Can only update applications in DRAFT status');
// ⚠️ Missing error code for client to handle programmatically
```

**Suggestion:** Include error codes in all responses:
```typescript
// error-response.type.ts
interface ErrorResponse {
  code: string;      // 'APPLICATION_NOT_DRAFT'
  message: string;   // Human readable
  details?: any;     // Additional context
}

// In service
throw new ServiceError(
  'Can only update applications in DRAFT status',
  'APPLICATION_NOT_DRAFT'  // Specific code
);

// GraphQL response
{
  "errors": [{
    "message": "Can only update applications in DRAFT status",
    "extensions": {
      "code": "APPLICATION_NOT_DRAFT",
      "statusCode": 400
    }
  }]
}
```

---

## 8. Performance Patterns

### 🟡 Warning: Missing Pagination Defaults

```typescript
// Some methods don't enforce pagination
async findByUser(userId: string, filters?: {...}): Promise<VisaApplication[]> {
  return this.prisma.visaApplication.findMany({
    where: { userId },
    // ⚠️ No limit! Could return thousands of records
  });
}
```

**Suggestion:**
```typescript
const DEFAULT_PAGE_SIZE = 50;
const MAX_PAGE_SIZE = 100;

async findByUser(
  userId: string, 
  filters?: {...},
  pagination = { page: 1, pageSize: DEFAULT_PAGE_SIZE }
): Promise<PaginatedResult<VisaApplication>> {
  const pageSize = Math.min(pagination.pageSize, MAX_PAGE_SIZE);
  // ...
}
```

---

## 📊 Code Quality Metrics Summary

| Category | Score | Issues |
|----------|-------|--------|
| Type Safety | 🔴 Poor | 50+ `any` usages |
| Code Duplication | 🟡 Fair | 3 major duplications |
| Naming | 🟡 Fair | Inconsistent patterns |
| File Organization | 🟢 Good | Clear monorepo structure |
| Test Coverage | 🔴 Poor | 0% for services |
| Documentation | 🟡 Fair | JSDoc missing |
| Error Handling | 🟡 Fair | Inconsistent patterns |

---

## 🎯 Action Items

### Critical
1. [ ] Add unit tests for critical services (VisaApplication, Payment)
2. [ ] Remove/type all `any` usages in resolvers
3. [ ] Create proper Input Types for all mutations

### High Priority
4. [ ] Extract duplicated status transition logic
5. [ ] Extract duplicated permission check logic
6. [ ] Standardize error handling pattern
7. [ ] Add JSDoc to all public service methods

### Medium Priority
8. [ ] Consistent file naming within modules
9. [ ] Move resolver data transformation to DTOs
10. [ ] Add pagination limits to all list methods
11. [ ] Add README to each lib

### Low Priority
12. [ ] Enable strict TypeScript mode
13. [ ] Add integration tests
14. [ ] Set up code coverage reporting

---

## ✅ What's Good

1. **Monorepo structure** - Clean separation with Nx
2. **Module organization** - NestJS modules well organized
3. **Base service pattern** - DRY for common operations
4. **Consistent file naming** - kebab-case with suffixes
5. **Guard patterns** - Consistent use of NestJS guards
6. **Service layer** - Business logic separated from resolvers

---

## 📝 Recommended ESLint Rules

```json
// .eslintrc.json additions
{
  "rules": {
    "@typescript-eslint/no-explicit-any": "error",
    "@typescript-eslint/explicit-function-return-type": "warn",
    "@typescript-eslint/no-unused-vars": "error",
    "@typescript-eslint/naming-convention": [
      "error",
      {
        "selector": "interface",
        "format": ["PascalCase"]
      },
      {
        "selector": "class",
        "format": ["PascalCase"]
      },
      {
        "selector": "function",
        "format": ["camelCase"]
      }
    ],
    "no-console": ["warn", { "allow": ["warn", "error"] }]
  }
}
```

