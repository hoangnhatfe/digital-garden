# 🔍 Code Review: GraphQL Resolvers

**Project:** visa-nest-mono  
**Path:** `apps/backend/src/app/`  
**Date:** 2025-01-27  
**Reviewer:** Claude (Deep Review Mode)

---

## 📋 Executive Summary

Resolvers có structure tốt với guards và decorators. Tuy nhiên có nhiều issues về input validation, N+1 queries, và type safety.

---

## 1. VisaApplicationResolver

**File:** `apps/backend/src/app/visa-application/visa-application.resolver.ts`

### 🔴 Critical: No Input Type - Too Many Args

```typescript
// Line 84-118
@Mutation(() => VisaApplication)
@UseGuards(GqlAuthGuard)
async createVisaApplication(
  @Args('serviceId', { type: () => String }) serviceId: string,
  @Args('numberOfTravelers', { type: () => Int, nullable: true, defaultValue: 1 }) numberOfTravelers: number,
  @Args('travelers', { type: () => GraphQLJSON, nullable: true }) travelers: any,
  @Args('travelerNationality', { type: () => String }) travelerNationality: string,
  @Args('passportNumber', { type: () => String }) passportNumber: string,
  @Args('passportExpiryDate', { type: () => String }) passportExpiryDate: string,
  @Args('email', { type: () => String }) email: string,
  @Args('phone', { type: () => String }) phone: string,
  @Args('arrivalDate', { type: () => String }) arrivalDate: string,
  @Args('departureDate', { type: () => String, nullable: true }) departureDate: string | undefined,
  @Args('travelerInfo', { type: () => GraphQLJSON, nullable: true }) travelerInfo: any,
  @Args('passportInfo', { type: () => GraphQLJSON, nullable: true }) passportInfo: any,
  @Args('contactInfo', { type: () => GraphQLJSON }) contactInfo: any,
  @Args('emergencyContact', { type: () => GraphQLJSON }) emergencyContact: any,
  @Args('travelDetails', { type: () => GraphQLJSON }) travelDetails: any,
  @Args('additionalInfo', { type: () => GraphQLJSON, nullable: true }) additionalInfo: any | undefined,
  @CurrentUser() user: any,
): Promise<VisaApplication>
```

**Issues:**
1. **17 individual args!** - Unreadable, hard to maintain
2. **`any` types everywhere** - No type safety
3. **No input validation** - Anything can be passed
4. **Dates as strings** - Should use GraphQL DateTime scalar

**Suggestion - Create Input Type:**
```typescript
// visa-application.dto.ts
import { InputType, Field, Int } from '@nestjs/graphql';
import { IsEmail, IsISO8601, IsNotEmpty, IsOptional, Length, Matches } from 'class-validator';
import { GraphQLJSON } from 'graphql-type-json';

@InputType()
export class TravelerInput {
  @Field()
  @IsNotEmpty()
  firstName: string;

  @Field()
  @IsNotEmpty()
  lastName: string;

  @Field()
  @Length(2, 3)
  nationality: string; // ISO country code

  @Field()
  @Matches(/^[A-Z0-9]{6,12}$/)
  passportNumber: string;

  @Field(() => Date)
  passportExpiryDate: Date;
  
  @Field()
  isMainApplicant: boolean;
}

@InputType()
export class ContactInfoInput {
  @Field({ nullable: true })
  @IsOptional()
  alternativePhone?: string;

  @Field()
  @IsNotEmpty()
  address: string;

  @Field()
  @IsNotEmpty()
  city: string;

  @Field()
  @Length(2, 3)
  country: string;

  @Field({ nullable: true })
  postalCode?: string;
}

@InputType()
export class CreateVisaApplicationInput {
  @Field()
  @IsNotEmpty()
  serviceId: string;

  @Field(() => Int, { defaultValue: 1 })
  numberOfTravelers: number;

  @Field(() => [TravelerInput])
  travelers: TravelerInput[];

  @Field()
  @IsEmail()
  email: string;

  @Field()
  @Matches(/^\+?[1-9]\d{1,14}$/, { message: 'Invalid phone number' })
  phone: string;

  @Field(() => Date)
  @IsISO8601()
  arrivalDate: Date;

  @Field(() => Date, { nullable: true })
  departureDate?: Date;

  @Field(() => ContactInfoInput)
  contactInfo: ContactInfoInput;

  // ... other fields with proper types
}

// In resolver
@Mutation(() => VisaApplication)
@UseGuards(GqlAuthGuard)
async createVisaApplication(
  @Args('input') input: CreateVisaApplicationInput,
  @CurrentUser() user: AuthenticatedUser,
): Promise<VisaApplication> {
  return this.visaApplicationService.createApplication(user.id, input);
}
```

### 🟡 Warning: Date Parsing in Resolver

```typescript
// Line 115-116
arrivalDate: new Date(arrivalDate),
departureDate: departureDate ? new Date(departureDate) : undefined,
```

**Issue:** Invalid date strings will create Invalid Date objects silently.

**Suggestion:**
```typescript
// Use a validated scalar or validate in input type
@Field(() => GraphQLISODateTime)
arrivalDate: Date; // Already a Date object

// Or validate manually
const arrival = new Date(arrivalDate);
if (isNaN(arrival.getTime())) {
  throw new BadRequestException('Invalid arrival date format');
}
```

### 🟡 Warning: Optional User Type

```typescript
// Line 150, 173, 202, etc.
@CurrentUser() user?: any,  // ⚠️ Optional and any!
```

**Issue:** User is optional even with GqlAuthGuard, and typed as `any`.

**Suggestion:**
```typescript
interface AuthenticatedUser {
  id: string;
  email: string;
  role: Role;
}

// In resolver - remove optional since guard ensures user exists
@CurrentUser() user: AuthenticatedUser,
```

---

## 2. PaymentResolver

**File:** `apps/backend/src/app/payment/payment.resolver.ts`

### 🟡 Warning: Unprotected Mutations

```typescript
// Line 67-76
@Mutation(() => CaptureResult, { name: 'capturePayment' })
async capturePayment(
  @Args('paymentId') paymentId: string,
  @Args('provider', { nullable: true }) provider?: string,
): Promise<CaptureResult> {
  // ⚠️ No authentication guard!
  return ...;
}

@Mutation(() => RefundResult, { name: 'refundPayment' })
async refundPayment(...) {
  // ⚠️ No authentication guard!
}
```

**Issue:** Anyone can capture or refund payments!

**Suggestion:**
```typescript
@Mutation(() => CaptureResult, { name: 'capturePayment' })
@UseGuards(GqlAuthGuard, RolesGuard)
@Roles(Role.ADMIN, Role.SUPER_ADMIN)  // Only admins can capture
async capturePayment(...)
```

### 🟡 Warning: Raw Response Exposed

```typescript
// Line 99-108
async createCheckoutSession(...): Promise<any> {
  return await this.paymentCommandService.createCheckoutSession({...});
}
```

**Issue:** 
- Returns `any` - no type safety
- May expose sensitive Stripe/PayPal internals

**Suggestion:**
```typescript
@ObjectType()
class CheckoutSessionResponse {
  @Field()
  sessionId: string;
  
  @Field()
  checkoutUrl: string;
  
  @Field({ nullable: true })
  expiresAt?: Date;
}

@Mutation(() => CheckoutSessionResponse)
async createCheckoutSession(...): Promise<CheckoutSessionResponse> {
  const result = await this.paymentCommandService.createCheckoutSession({...});
  return {
    sessionId: result.raw.id,
    checkoutUrl: result.raw.url,
    expiresAt: result.raw.expires_at ? new Date(result.raw.expires_at * 1000) : undefined,
  };
}
```

---

## 3. UserResolver

**File:** `apps/backend/src/app/user/user.resolver.ts`

### 🔴 Critical: Unprotected User Queries

```typescript
// Line 24-26
@Query(() => [User])
async users() {
  return this.userService.findAll();  // ⚠️ No auth! Lists all users!
}

@Query(() => User, { nullable: true })
async user(@Args('id', { type: () => ID }) id: string) {
  return this.userService.findOne({ id });  // ⚠️ No auth! Any user by ID!
}
```

**Issue:** Anyone can list all users or get any user by ID!

**Suggestion:**
```typescript
@Query(() => [User])
@UseGuards(GqlAuthGuard, RolesGuard)
@Roles(Role.ADMIN, Role.SUPER_ADMIN)
async users() {
  return this.userService.findAll();
}

@Query(() => User, { nullable: true })
@UseGuards(GqlAuthGuard)
async user(
  @Args('id', { type: () => ID }) id: string,
  @CurrentUser() currentUser: AuthenticatedUser,
) {
  // Users can only see themselves, admins can see anyone
  if (currentUser.id !== id && !ADMIN_ROLES.includes(currentUser.role)) {
    throw new ForbiddenException('Cannot view other users');
  }
  return this.userService.findOne({ id });
}
```

### 🟡 Warning: User Posts Exposed

```typescript
// Line 30-33
@Query(() => [Post])
async userPosts(@Args('userId') userId: string) {
  return this.userService.findUserPosts(userId);
  // ⚠️ Can see draft posts of any user!
}
```

**Suggestion:** Filter to only public posts, or require auth.

---

## 4. ServiceResolver

**File:** `apps/backend/src/app/service/service.resolver.ts`

### 🟢 Info: Good Public/Admin Separation

```typescript
// Public queries - no guards
@Query(() => [Service])
async services(...) { ... }

// Admin queries - with guards
@Query(() => ServicePaginatedResponse)
@UseGuards(GqlAuthGuard, RolesGuard)
@Roles(Role.ADMIN, Role.SUPER_ADMIN)
async listServices(...) { ... }
```

**Good:** Clear separation between public and admin endpoints.

### 🟡 Warning: Input Not Validated

```typescript
// Line 107-130
async createService(
  @Args('name', { type: () => String }) name: string,
  @Args('basePrice', { type: () => Int }) basePrice: number,
  // ... many args
)
```

**Issue:** No validation on name length, price range, etc.

**Suggestion:**
```typescript
@InputType()
export class CreateServiceInput {
  @Field()
  @Length(3, 100)
  name: string;

  @Field()
  @IsNotEmpty()
  categoryId: string;

  @Field(() => Int)
  @Min(0)
  @Max(1000000000) // 1 billion max
  basePrice: number;

  // ...
}
```

---

## 5. PostResolver

**File:** `apps/backend/src/app/post/post.resolver.ts`

### 🟡 Warning: N+1 Query in ResolveField

```typescript
// Line 92-95
@ResolveField(() => User)
async author(@Parent() post: Post): Promise<User> {
  return this.userService.findOne({ id: post.authorId });
  // ⚠️ N+1 query! Each post triggers author query
}

@ResolveField(() => [PostTag])
async tags(@Parent() post: Post): Promise<PostTag[]> {
  return this.postService.getTags(post.id);
  // ⚠️ Another N+1!
}

@ResolveField(() => [PostCategory])
async postCategories(@Parent() post: Post): Promise<PostCategory[]> {
  return this.postService.getPostCategories(post.id);
  // ⚠️ Another N+1!
}
```

**Issue:** Listing 10 posts = 1 + 10 + 10 + 10 = **31 queries!**

**Suggestion - Option 1: Include in main query:**
```typescript
// In PostService
async findAll(): Promise<Post[]> {
  return this.prisma.post.findMany({
    include: {
      author: true,
      tags: true,
      postCategories: true,
    },
    orderBy: { createdAt: 'desc' }
  });
}

// In resolver - no ResolveField needed if included
```

**Suggestion - Option 2: DataLoader (for complex cases):**
```typescript
// author.loader.ts
@Injectable()
export class AuthorLoader {
  constructor(private prisma: PrismaService) {}
  
  createLoader() {
    return new DataLoader<string, User>(async (ids) => {
      const users = await this.prisma.user.findMany({
        where: { id: { in: [...ids] } }
      });
      const userMap = new Map(users.map(u => [u.id, u]));
      return ids.map(id => userMap.get(id));
    });
  }
}

// In resolver
@ResolveField(() => User)
async author(
  @Parent() post: Post,
  @Context() ctx: { loaders: { author: DataLoader<string, User> } }
): Promise<User> {
  return ctx.loaders.author.load(post.authorId);
}
```

### 🔴 Critical: No Auth on Mutations

```typescript
// Line 56-58
@Mutation(() => Post)
async createPost(@Args('input') input: PostCreateInput): Promise<Post> {
  // ⚠️ Anyone can create posts!
  return this.postService.createForResolver(input);
}

@Mutation(() => Post)
async updatePost(...) {
  // ⚠️ Anyone can update any post!
}

@Mutation(() => Boolean)
async deletePost(...) {
  // ⚠️ Anyone can delete any post!
}
```

**Suggestion:**
```typescript
@Mutation(() => Post)
@UseGuards(GqlAuthGuard, RolesGuard)
@ModeratorOrAdmin()
async createPost(
  @Args('input') input: PostCreateInput,
  @CurrentUser() user: AuthenticatedUser,
): Promise<Post> {
  return this.postService.createForResolver({
    ...input,
    authorId: user.id, // Force author to be current user
  });
}
```

---

## 6. MediaResolver

**File:** `apps/backend/src/app/media/media.resolver.ts`

### 🟢 Info: Good Guard Application

```typescript
@Resolver(() => Media)
@UseGuards(GqlAuthGuard, RolesGuard)  // ✅ Applied to entire resolver
export class MediaResolver { ... }
```

**Good:** Guards at resolver level protect all endpoints.

### 🟡 Warning: File Upload Size Not Validated

```typescript
// Line 64-85
async uploadMedia(
  @Args({ name: 'file', type: () => GraphQLUpload }) fileUpload: Promise<FileUpload>,
  // ...
) {
  const file = await fileUpload;
  // ⚠️ No size check before processing!
  const uploadFile = await this.uploadService.createUploadFileFromStream(file);
}
```

**Issue:** Large files could consume memory before being rejected.

**Suggestion:**
```typescript
// In NestJS main.ts or middleware
app.use(graphqlUploadExpress({ 
  maxFileSize: 10 * 1024 * 1024, // 10MB
  maxFiles: 5,
}));

// Or in resolver
const file = await fileUpload;
if (file.size && file.size > MAX_FILE_SIZE) {
  throw new BadRequestException('File too large');
}
```

### 🟡 Warning: Error Not Sanitized

```typescript
// Line 98
throw new Error(uploadResult.error || 'Failed to upload file');
```

**Issue:** Internal error message exposed to client.

**Suggestion:**
```typescript
if (!uploadResult.success) {
  this.logger.error('Upload failed', uploadResult.error);
  throw new BadRequestException('Failed to upload file. Please try again.');
}
```

---

## 7. AuthResolver

**File:** `apps/backend/src/app/auth/auth.resolver.ts`

### 🟡 Warning: Error Message Exposure

```typescript
// Line 24-34
@Mutation(() => AuthResponse)
async signUp(@Args('input') input: SignUpInput) {
  try {
    // ...
  } catch (error) {
    console.error("SignUp error:", error);
    return { success: false, error: error.message };  // ⚠️ Full error to client
  }
}
```

**Issue:** Internal errors exposed. Could leak:
- Database connection errors
- Prisma schema details
- Stack traces

**Suggestion:**
```typescript
catch (error) {
  this.logger.error('SignUp failed', error);
  
  // Map known errors to user-friendly messages
  if (error.code === 'P2002') {
    return { success: false, error: 'Email already registered' };
  }
  
  return { success: false, error: 'Registration failed. Please try again.' };
}
```

### 🟡 Warning: No Rate Limiting

```typescript
@Mutation(() => AuthResponse)
async signIn(...) { ... }

@Mutation(() => AuthResponse)
async requestPasswordReset(...) { ... }
```

**Issue:** No rate limiting on auth endpoints - vulnerable to brute force.

**Suggestion:** Add throttling:
```typescript
// throttle.guard.ts
import { ThrottlerGuard } from '@nestjs/throttler';

@Resolver()
export class AuthResolver {
  @Mutation(() => AuthResponse)
  @UseGuards(ThrottlerGuard)
  @Throttle({ default: { limit: 5, ttl: 60000 } }) // 5 attempts per minute
  async signIn(...) { ... }
  
  @Mutation(() => AuthResponse)
  @UseGuards(ThrottlerGuard)
  @Throttle({ default: { limit: 3, ttl: 300000 } }) // 3 attempts per 5 minutes
  async requestPasswordReset(...) { ... }
}
```

---

## 📊 Resolver Issues Summary

| Resolver | Auth Issues | Validation | N+1 Queries | Type Safety |
|----------|-------------|------------|-------------|-------------|
| VisaApplication | ✅ Good | 🔴 Poor | ⚪ Unknown | 🔴 Poor |
| Payment | 🔴 Missing | 🟡 Partial | ⚪ N/A | 🟡 Partial |
| User | 🔴 Missing | 🟡 Partial | ⚪ Unknown | 🟡 Partial |
| Service | ✅ Good | 🟡 Partial | 🟢 OK | 🟢 OK |
| Post | 🔴 Missing | 🟡 Partial | 🔴 Has N+1 | 🟡 Partial |
| Media | ✅ Good | 🟡 Partial | 🟢 OK | 🟢 OK |
| Auth | ✅ Good | 🟡 Partial | ⚪ N/A | 🟡 Partial |

---

## 🎯 Action Items

### Critical (Security)
1. [ ] Add auth guards to UserResolver queries
2. [ ] Add auth guards to PostResolver mutations
3. [ ] Add role guards to PaymentResolver capture/refund
4. [ ] Add rate limiting to AuthResolver

### High Priority (Functionality)
5. [ ] Create proper InputTypes for VisaApplication
6. [ ] Fix N+1 queries in PostResolver
7. [ ] Validate file upload sizes
8. [ ] Sanitize error messages

### Medium Priority (Quality)
9. [ ] Type `CurrentUser()` properly, remove `any`
10. [ ] Add validation decorators to all inputs
11. [ ] Create typed response objects for payments
12. [ ] Add DataLoader for relationships

### Low Priority (Maintenance)
13. [ ] Document public vs protected endpoints
14. [ ] Add GraphQL complexity limits
15. [ ] Add query depth limiting

---

## ✅ What's Good

1. **Guard pattern** - Consistent use of GqlAuthGuard and RolesGuard
2. **Roles decorator** - Clean role-based access control
3. **CurrentUser decorator** - Easy access to authenticated user
4. **Service separation** - Resolvers delegate to services
5. **Pagination support** - Many endpoints support pagination
6. **Public/Admin split** - Clear separation in ServiceResolver

---

## 📝 Suggested Input Types (Complete Example)

```typescript
// visa-application-input.types.ts

import { InputType, Field, Int, ObjectType } from '@nestjs/graphql';
import { 
  IsEmail, IsNotEmpty, IsOptional, IsISO8601, 
  Length, Matches, Min, Max, ValidateNested 
} from 'class-validator';
import { Type } from 'class-transformer';

@InputType()
export class TravelerDocumentInput {
  @Field()
  @IsNotEmpty()
  documentType: string; // 'passport', 'photo', etc.

  @Field()
  mediaId: string;

  @Field({ nullable: true })
  description?: string;
}

@InputType()
export class TravelerInput {
  @Field()
  @IsNotEmpty()
  @Length(1, 100)
  firstName: string;

  @Field()
  @IsNotEmpty()
  @Length(1, 100)
  lastName: string;

  @Field()
  @Length(2, 3)
  nationality: string;

  @Field()
  @Matches(/^[A-Z0-9]{6,15}$/, { message: 'Invalid passport number format' })
  passportNumber: string;

  @Field()
  @IsISO8601()
  passportExpiryDate: string;

  @Field(() => Boolean, { defaultValue: false })
  isMainApplicant: boolean;

  @Field(() => [TravelerDocumentInput], { nullable: true })
  @ValidateNested({ each: true })
  @Type(() => TravelerDocumentInput)
  documents?: TravelerDocumentInput[];
}

@InputType()
export class ContactInfoInput {
  @Field({ nullable: true })
  alternativePhone?: string;

  @Field()
  @IsNotEmpty()
  address: string;

  @Field()
  @IsNotEmpty()
  city: string;

  @Field()
  @Length(2, 3)
  country: string;

  @Field({ nullable: true })
  postalCode?: string;
}

@InputType()
export class EmergencyContactInput {
  @Field()
  @IsNotEmpty()
  name: string;

  @Field()
  @Matches(/^\+?[1-9]\d{1,14}$/)
  phone: string;

  @Field()
  @IsNotEmpty()
  relation: string;

  @Field({ nullable: true })
  address?: string;
}

@InputType()
export class TravelDetailsInput {
  @Field()
  @IsNotEmpty()
  purpose: string;

  @Field({ nullable: true })
  intendedStayDuration?: string;

  @Field({ nullable: true })
  accommodationName?: string;

  @Field({ nullable: true })
  accommodationAddress?: string;
}

@InputType()
export class CreateVisaApplicationInput {
  @Field()
  @IsNotEmpty()
  serviceId: string;

  @Field(() => Int, { defaultValue: 1 })
  @Min(1)
  @Max(20)
  numberOfTravelers: number;

  @Field(() => [TravelerInput])
  @ValidateNested({ each: true })
  @Type(() => TravelerInput)
  travelers: TravelerInput[];

  @Field()
  @IsEmail()
  email: string;

  @Field()
  @Matches(/^\+?[1-9]\d{1,14}$/, { message: 'Invalid phone number' })
  phone: string;

  @Field()
  @IsISO8601()
  arrivalDate: string;

  @Field({ nullable: true })
  @IsOptional()
  @IsISO8601()
  departureDate?: string;

  @Field(() => ContactInfoInput)
  @ValidateNested()
  @Type(() => ContactInfoInput)
  contactInfo: ContactInfoInput;

  @Field(() => EmergencyContactInput)
  @ValidateNested()
  @Type(() => EmergencyContactInput)
  emergencyContact: EmergencyContactInput;

  @Field(() => TravelDetailsInput)
  @ValidateNested()
  @Type(() => TravelDetailsInput)
  travelDetails: TravelDetailsInput;
}

// Usage in resolver:
@Mutation(() => VisaApplication)
@UseGuards(GqlAuthGuard)
async createVisaApplication(
  @Args('input', { type: () => CreateVisaApplicationInput }) input: CreateVisaApplicationInput,
  @CurrentUser() user: AuthenticatedUser,
): Promise<VisaApplication> {
  return this.visaApplicationService.createApplication(user.id, input);
}
```

