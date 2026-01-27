# 🔍 Code Review: Service Layer

**Project:** visa-nest-mono  
**Path:** `libs/shared-service/src/lib/`  
**Date:** 2025-01-27  
**Reviewer:** Claude (Deep Review Mode)

---

## 📋 Executive Summary

Service layer được thiết kế với **CQRS-lite pattern** (separate query/command services). Tuy nhiên có nhiều issues về error handling, type safety, và potential race conditions.

---

## 1. BaseService - Foundation Issues

**File:** `libs/shared-service/src/lib/base/base.service.ts`

### 🟡 Warning: Generic Error Swallowing

```typescript
// Line 65-79
async findOne(where: WhereInput): Promise<T | null> {
  try {
    const model = this.getModel();
    const result = await model.findUnique({
      where: this.transformWhereInput(where),
    });
    return result ? this.transformResult(result) : null;
  } catch (error) {
    throw new ServiceError(
      `Failed to find ${this.modelName}`,  // ⚠️ Generic message
      ErrorCode.DATABASE_ERROR,
      error
    );
  }
}
```

**Issue:** 
- Original error message lost in generic wrapper
- Hard to debug which field caused the error
- Prisma errors (P2002, P2025) không được handle riêng

**Suggestion:**
```typescript
async findOne(where: WhereInput): Promise<T | null> {
  try {
    const model = this.getModel();
    const result = await model.findUnique({
      where: this.transformWhereInput(where),
    });
    return result ? this.transformResult(result) : null;
  } catch (error) {
    // Handle Prisma specific errors
    if (error instanceof Prisma.PrismaClientKnownRequestError) {
      if (error.code === 'P2025') {
        return null; // Record not found - return null instead of throwing
      }
      throw new ServiceError(
        `Database error [${error.code}]: ${error.message}`,
        ErrorCode.DATABASE_ERROR,
        error
      );
    }
    throw new ServiceError(
      `Failed to find ${this.modelName}: ${(error as Error).message}`,
      ErrorCode.DATABASE_ERROR,
      error
    );
  }
}
```

### 🟡 Warning: No Transaction Support in Base

```typescript
export abstract class BaseService<T, CreateInput, UpdateInput, WhereInput = { id: string }> {
  // ⚠️ No transaction methods!
}
```

**Issue:** Services extend BaseService nhưng không có built-in transaction support.

**Suggestion:**
```typescript
export abstract class BaseService<...> {
  /**
   * Execute operations in a transaction
   */
  protected async withTransaction<R>(
    fn: (tx: Prisma.TransactionClient) => Promise<R>
  ): Promise<R> {
    return this.prisma.$transaction(fn);
  }
}
```

---

## 2. VisaApplicationService - Critical Issues

**File:** `libs/shared-service/src/lib/visa-application/visa-application.service.ts`

### 🔴 Critical: Race Condition in Application Number Generation

```typescript
// Line 42-64
private async generateApplicationNumber(): Promise<string> {
  const year = new Date().getFullYear();
  const prefix = `VA-${year}-`;

  const lastApplication = await this.prisma.visaApplication.findFirst({
    where: { applicationNumber: { startsWith: prefix } },
    orderBy: { applicationNumber: 'desc' },
    select: { applicationNumber: true },
  });

  let nextNumber = 1;
  if (lastApplication) {
    const lastNumber = parseInt(lastApplication.applicationNumber.split('-')[2]);
    nextNumber = lastNumber + 1;
  }

  return `${prefix}${nextNumber.toString().padStart(6, '0')}`;
}
```

**Issue:** 
- **Race condition!** Two concurrent requests can get same number
- No transaction/lock mechanism
- No retry on conflict

**Suggestion - Option 1: Database Sequence**
```typescript
// In schema.prisma
model ApplicationCounter {
  year    Int    @id
  counter Int    @default(0)
  
  @@map("application_counters")
}

// In service
private async generateApplicationNumber(): Promise<string> {
  const year = new Date().getFullYear();
  
  // Atomic increment
  const result = await this.prisma.applicationCounter.upsert({
    where: { year },
    update: { counter: { increment: 1 } },
    create: { year, counter: 1 },
  });
  
  return `VA-${year}-${result.counter.toString().padStart(6, '0')}`;
}
```

**Suggestion - Option 2: UUID-based**
```typescript
private generateApplicationNumber(): string {
  const year = new Date().getFullYear();
  const randomPart = nanoid(8).toUpperCase(); // e.g., "XK3M9NPQ"
  return `VA-${year}-${randomPart}`;
}
```

### 🔴 Critical: No Transaction for Application Creation

```typescript
// Line 225-310
async createApplication(userId: string, data: {...}): Promise<VisaApplication> {
  // ... validation ...
  
  // ⚠️ Two separate database calls without transaction!
  const application = await this.prisma.visaApplication.create({...});
  
  await this.prisma.applicationStatusHistory.create({...});
  
  // If this fails, application is created but no history!
  
  // ⚠️ More operations follow without transaction
  if (data.travelers && Array.isArray(data.travelers)) {
    for (const traveler of data.travelers) {
      // Multiple document creates...
    }
  }
}
```

**Issue:**
- Application created but history might fail
- Documents partially created on error
- No rollback mechanism

**Suggestion:**
```typescript
async createApplication(userId: string, data: {...}): Promise<VisaApplication> {
  // Validation outside transaction
  const service = await this.prisma.service.findUnique({...});
  if (!service) throw new NotFoundException('Service not found');
  this.validatePassportExpiry(data.passportExpiryDate, data.arrivalDate);
  
  // All DB operations in transaction
  return this.prisma.$transaction(async (tx) => {
    const applicationNumber = await this.generateApplicationNumber();
    
    const application = await tx.visaApplication.create({
      data: { applicationNumber, ...otherData },
      include: { service: true, user: { select: {...} } },
    });
    
    await tx.applicationStatusHistory.create({
      data: {
        applicationId: application.id,
        fromStatus: null,
        toStatus: ApplicationStatus.DRAFT,
        changedById: userId,
        notes: 'Application created',
      },
    });
    
    // Create documents in same transaction
    if (data.travelers?.length) {
      await this.createDocumentsForTravelers(tx, application.id, data.travelers);
    }
    
    return application;
  });
}
```

### 🟡 Warning: Type Casting as String

```typescript
// Multiple occurrences - Line 47, 143, 178, etc.
const isStaff = [Role.ADMIN as string, Role.SUPER_ADMIN as string, Role.MODERATOR as string].includes(userRole as string);
```

**Issue:** Unnecessary casting, makes code harder to read.

**Suggestion:**
```typescript
const STAFF_ROLES: Role[] = [Role.ADMIN, Role.SUPER_ADMIN, Role.MODERATOR];
const isStaff = STAFF_ROLES.includes(userRole);
```

### 🟡 Warning: Error Silently Swallowed in Document Creation

```typescript
// Line 299-310
for (const doc of traveler.documents) {
  if (doc.mediaId) {
    try {
      await this.prisma.applicationDocument.create({...});
    } catch (error) {
      console.error(`Failed to create document...`);
      // ⚠️ Continue silently! Document lost!
    }
  }
}
```

**Issue:** If document creation fails, application is created but documents are missing. User not notified.

**Suggestion:**
```typescript
// Collect errors and report at end
const documentErrors: string[] = [];

for (const doc of traveler.documents) {
  try {
    await tx.applicationDocument.create({...});
  } catch (error) {
    documentErrors.push(`Failed to link document ${doc.documentType}: ${error.message}`);
  }
}

if (documentErrors.length > 0) {
  this.logger.warn(`Application ${application.id} created with document errors`, documentErrors);
  // Optionally: add to application metadata for admin review
}
```

### 🟡 Warning: Magic Numbers

```typescript
// Line 207
if (numberOfTravelers >= 5) {
  total = total * 0.9;  // ⚠️ Magic number: 10% discount
}
```

**Suggestion:**
```typescript
const GROUP_DISCOUNT_THRESHOLD = 5;
const GROUP_DISCOUNT_PERCENTAGE = 0.10;

if (numberOfTravelers >= GROUP_DISCOUNT_THRESHOLD) {
  total = total * (1 - GROUP_DISCOUNT_PERCENTAGE);
}
```

---

## 3. ApplicationWorkflowService

**File:** `libs/shared-service/src/lib/visa-application/application-workflow.service.ts`

### 🟡 Warning: Duplicate Status Transition Logic

```typescript
// In ApplicationWorkflowService - Line 21-37
private readonly validTransitions: Record<ApplicationStatus, ApplicationStatus[]> = {
  [ApplicationStatus.DRAFT]: [ApplicationStatus.SUBMITTED, ApplicationStatus.CANCELLED],
  // ...
};

// ALSO in VisaApplicationService - Line 80-97
private validateStatusTransition(from: ApplicationStatus, to: ApplicationStatus): void {
  const validTransitions: Record<ApplicationStatus, ApplicationStatus[]> = {
    [ApplicationStatus.DRAFT]: [ApplicationStatus.SUBMITTED, ApplicationStatus.CANCELLED],
    // ... same logic duplicated!
  };
}
```

**Issue:** Same transition logic in two places - will diverge over time.

**Suggestion:** Single source of truth:
```typescript
// workflow.constants.ts
export const VALID_STATUS_TRANSITIONS: Record<ApplicationStatus, ApplicationStatus[]> = {
  [ApplicationStatus.DRAFT]: [ApplicationStatus.SUBMITTED, ApplicationStatus.CANCELLED],
  // ...
};

// Both services import from constants
import { VALID_STATUS_TRANSITIONS } from './workflow.constants';
```

### 🟡 Warning: Hard-coded Required Documents

```typescript
// Line 83-85
const requiredDocTypes = ['passport', 'photo'];
// ⚠️ Hard-coded! Should come from Service configuration
```

**Suggestion:**
```typescript
// Should be configurable per service
const service = await this.prisma.service.findUnique({
  where: { id: application.serviceId },
  select: { requirements: true }, // ['passport', 'photo', 'bank_statement']
});

const requiredDocTypes = service?.requirements || ['passport', 'photo'];
```

---

## 4. PaymentService

**File:** `libs/shared-service/src/lib/payments/payment.service.ts`

### 🟢 Info: Good Provider Pattern

```typescript
private providers = new Map<PaymentProviderType, IPaymentProvider>();

private getProvider(provider?: PaymentProviderType): IPaymentProvider {
  const providerType = provider || this.defaultProvider;
  const providerInstance = this.providers.get(providerType);
  // ...
}
```

**Good:** Clean provider registry pattern. Easy to add new providers.

### 🟡 Warning: No Idempotency Key Support

```typescript
async createPayment(input: CreatePaymentInput, provider?: PaymentProviderType): Promise<CreatePaymentResult> {
  return this.getProvider(provider).createPayment(input);
  // ⚠️ No idempotency key passed!
}
```

**Issue:** Duplicate payment requests can create multiple charges.

**Suggestion:**
```typescript
interface CreatePaymentInput {
  // ... existing fields
  idempotencyKey?: string; // 👈 Add support
}

// In StripePaymentProvider
const paymentIntent = await this.stripe.paymentIntents.create(
  { ... },
  { idempotencyKey: input.idempotencyKey }  // 👈 Pass to Stripe
);
```

---

## 5. StripePaymentProvider

**File:** `libs/shared-service/src/lib/payments/providers/stripe-payment.provider.ts`

### 🟡 Warning: Hardcoded Stripe API Version

```typescript
// Line 21-23
this.stripe = new Stripe(apiKey, {
  apiVersion: '2025-10-29.clover',  // ⚠️ Hardcoded future version
});
```

**Issue:** 
- API version hardcoded in code
- "2025-10-29.clover" is a weird version string (future date + clover?)

**Suggestion:**
```typescript
this.stripe = new Stripe(apiKey, {
  apiVersion: process.env.STRIPE_API_VERSION || '2023-10-16',
});
```

### 🟡 Warning: Webhook Secret from ENV Inside Method

```typescript
// Line 66-68
async parseAndVerifyWebhook(event: WebhookEvent) {
  // ...
  const webhookSecret = process.env['STRIPE_WEBHOOK_SECRET'];
  // ⚠️ Reading ENV inside method, not in constructor
}
```

**Issue:** 
- Not injected via constructor
- Hard to test
- Inconsistent with other config

**Suggestion:**
```typescript
export class StripePaymentProvider {
  private readonly webhookSecret?: string;
  
  constructor(apiKey: string, webhookSecret?: string) {
    this.stripe = new Stripe(apiKey, {...});
    this.webhookSecret = webhookSecret;
  }
}

// In PaymentService initialization
new StripePaymentProvider(
  configs.stripe.apiKey,
  configs.stripe.webhookSecret
);
```

---

## 6. PostService

**File:** `libs/shared-service/src/lib/post/post.service.ts`

### 🟡 Warning: Inconsistent Return Types

```typescript
// Line 79
async findByTitle(title: string): Promise<Post[]>  // Returns array

// Line 91  
async findPublished(): Promise<Post[]>  // Returns array

// Line 252
async findWithPagination(...): Promise<{ posts: Post[]; total: number; totalPages: number }>
// Different structure!
```

**Issue:** Inconsistent return types - some return arrays, some return paginated objects.

**Suggestion:** Standardize on paginated response:
```typescript
interface PaginatedResponse<T> {
  items: T[];
  pageInfo: {
    page: number;
    pageSize: number;
    total: number;
    pageCount: number;
  };
}

// All methods return this structure
async findByTitle(title: string, pagination?: PaginationInput): Promise<PaginatedResponse<Post>>
```

### 🟡 Warning: SQL Injection Potential in processTags

```typescript
// Line 64-86
private processTags(tags?: string | ...): any {
  if (typeof tags === 'string') {
    tagArray = tags.split(',').map(tag => tag.trim()).filter(Boolean);
  }
  // ...
  return {
    connectOrCreate: tagArray.map(tagName => {
      const slug = PostCategoryValidator.generateSlug(tagName);
      return {
        where: { slug },
        create: { name: tagName, slug }  // ⚠️ tagName directly used
      };
    })
  };
}
```

**Issue:** While Prisma prevents SQL injection, malicious tag names could cause issues.

**Suggestion:** Validate/sanitize tag names:
```typescript
const MAX_TAG_LENGTH = 50;
const TAG_PATTERN = /^[a-zA-Z0-9\s\-_]+$/;

private sanitizeTagName(name: string): string {
  const trimmed = name.trim().slice(0, MAX_TAG_LENGTH);
  if (!TAG_PATTERN.test(trimmed)) {
    throw new ServiceError('Invalid tag name', ErrorCode.VALIDATION_ERROR);
  }
  return trimmed;
}
```

---

## 7. MediaService

**File:** `libs/shared-service/src/lib/media/media.service.ts`

### 🟢 Info: Good Separation of Concerns

```typescript
constructor(
  prisma: PrismaService,
  private readonly queryService: MediaQueryService,
  private readonly commandService: MediaCommandService,
  private readonly folderService: MediaFolderService,
  private readonly uploadService: UploadService,
) {}
```

**Good:** Clear CQRS pattern with dedicated services.

### 🟡 Warning: No File Validation in fetchAndUploadFromUrl

```typescript
// Line 221-260
async fetchAndUploadFromUrl(url: string, userId: string): Promise<...> {
  const response = await fetch(url);
  const buffer = Buffer.from(await response.arrayBuffer());
  // ⚠️ No size limit check!
  // ⚠️ No content scanning!
}
```

**Issues:**
- No file size limit - could download gigabytes
- No malware scanning
- URL could point to internal services (SSRF)

**Suggestion:**
```typescript
const MAX_FETCH_SIZE = 10 * 1024 * 1024; // 10MB
const ALLOWED_HOSTS_PATTERN = /^https?:\/\/(images\.|cdn\.|www\.)/;

async fetchAndUploadFromUrl(url: string, userId: string) {
  // SSRF protection
  const parsedUrl = new URL(url);
  if (!ALLOWED_HOSTS_PATTERN.test(url) || parsedUrl.hostname === 'localhost') {
    throw new Error('URL not allowed');
  }
  
  const response = await fetch(url);
  
  // Size check
  const contentLength = response.headers.get('content-length');
  if (contentLength && parseInt(contentLength) > MAX_FETCH_SIZE) {
    throw new Error('File too large');
  }
  
  // ... rest of implementation
}
```

---

## 8. ApplicationDocumentService

**File:** `libs/shared-service/src/lib/visa-application/application-document.service.ts`

### 🟢 Info: Good Security Practice

```typescript
// Line 76
async uploadDocument(...) {
  // ...
  const uploadResult = await this.uploadService.uploadFile({
    // ...
    acl: 'private',  // ✅ Private by default!
  });
  
  const media = await this.prisma.media.create({
    data: {
      // ...
      visibility: MediaVisibility.PRIVATE,  // ✅ Private!
    },
  });
}
```

**Good:** Customer documents correctly marked as private.

### 🟡 Warning: Inconsistent Permission Checks

```typescript
// In checkApplicationAccess (Line 36)
const isStaff = [Role.ADMIN as string, Role.SUPER_ADMIN as string, Role.MODERATOR as string].includes(userRole as string);

// In verifyDocument (Line 198) - no permission check at all!
async verifyDocument(documentId: string, staffId: string, ...) {
  // ⚠️ Assumes caller is staff, but doesn't verify!
}
```

**Issue:** `verifyDocument` trusts that `staffId` is actually staff.

**Suggestion:**
```typescript
async verifyDocument(
  documentId: string,
  staffId: string,
  staffRole: Role,  // 👈 Pass role
  approved: boolean,
  rejectionReason?: string
) {
  // Verify staff role
  if (![Role.ADMIN, Role.SUPER_ADMIN, Role.MODERATOR].includes(staffRole)) {
    throw new ForbiddenException('Only staff can verify documents');
  }
  // ... rest of implementation
}
```

---

## 📊 Code Smells Summary

| Issue Type | Count | Severity |
|------------|-------|----------|
| Race Conditions | 1 | 🔴 Critical |
| Missing Transactions | 3 | 🔴 Critical |
| Error Handling | 4 | 🟡 Warning |
| Type Safety | 6 | 🟡 Warning |
| Code Duplication | 2 | 🟡 Warning |
| Magic Numbers | 3 | 🟡 Warning |
| Security (SSRF) | 1 | 🟡 Warning |

---

## 🎯 Action Items

### Critical (Do Immediately)
1. [ ] Fix race condition in `generateApplicationNumber()`
2. [ ] Wrap `createApplication()` in transaction
3. [ ] Add transaction support to BaseService

### High Priority
4. [ ] Unify status transition logic (single source of truth)
5. [ ] Add idempotency key support to payments
6. [ ] Fix SSRF vulnerability in `fetchAndUploadFromUrl()`
7. [ ] Add role verification to `verifyDocument()`

### Medium Priority
8. [ ] Standardize return types across services
9. [ ] Extract magic numbers to constants
10. [ ] Improve error messages with context
11. [ ] Remove type casting (as string)

### Low Priority
12. [ ] Add input validation/sanitization
13. [ ] Move Stripe API version to config
14. [ ] Add logging for document creation failures

---

## ✅ What's Good

1. **CQRS-lite pattern** - Query/Command separation in Media, Service modules
2. **Consistent error class** - ServiceError with error codes
3. **Private by default** for customer documents
4. **Logger usage** - Good logging throughout
5. **Base service abstraction** - DRY for common operations
6. **Provider pattern** - Clean payment provider abstraction

