# 🔒 Security Audit (v2)

**Severity Levels:** 🔴 Critical | 🟡 High | 🟢 Medium | ⚪ Low

---

## 🔴 Critical Issues (Fix Immediately)

### 1. UserResolver - Unprotected Queries

**File:** `apps/backend/src/app/user/user.resolver.ts`

```typescript
// ❌ CRITICAL: Anyone can list ALL users
@Query(() => [User])
async users() {
  return this.userService.findAll();
}

// ❌ CRITICAL: Anyone can view ANY user by ID
@Query(() => User, { nullable: true })
async user(@Args('id', { type: () => ID }) id: string) {
  return this.userService.findOne({ id });
}
```

**Impact:** 
- Exposes all user emails, names, roles
- GDPR violation
- User enumeration attack vector

**Fix:**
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
  @CurrentUser() currentUser: User
) {
  // Users can only view their own profile
  if (currentUser.id !== id && 
      !['ADMIN', 'SUPER_ADMIN'].includes(currentUser.role)) {
    throw new ForbiddenException();
  }
  return this.userService.findOne({ id });
}
```

---

### 2. PostResolver - Unprotected Mutations

**File:** `apps/backend/src/app/post/post.resolver.ts`

```typescript
// ❌ CRITICAL: Anyone can create posts
@Mutation(() => Post)
async createPost(@Args('input') input: PostCreateInput) {
  return this.postService.createForResolver(input);
}

// ❌ CRITICAL: Anyone can update ANY post
@Mutation(() => Post)
async updatePost(
  @Args('id', { type: () => ID }) id: string,
  @Args('input') input: PostUpdateInput,
) {
  return this.postService.updateForResolver(id, input);
}

// ❌ CRITICAL: Anyone can delete ANY post
@Mutation(() => Boolean)
async deletePost(@Args('id', { type: () => ID }) id: string) {
  await this.postService.deleteForResolver(id);
  return true;
}
```

**Impact:**
- Content injection/spam
- Data destruction
- SEO manipulation

**Fix:**
```typescript
@Mutation(() => Post)
@UseGuards(GqlAuthGuard)
async createPost(
  @Args('input') input: PostCreateInput,
  @CurrentUser() user: User
) {
  return this.postService.createForResolver({ ...input, authorId: user.id });
}

@Mutation(() => Post)
@UseGuards(GqlAuthGuard)
async updatePost(
  @Args('id', { type: () => ID }) id: string,
  @Args('input') input: PostUpdateInput,
  @CurrentUser() user: User
) {
  const post = await this.postService.findOne({ id });
  if (post.authorId !== user.id && !['ADMIN', 'MODERATOR'].includes(user.role)) {
    throw new ForbiddenException('Can only edit your own posts');
  }
  return this.postService.updateForResolver(id, input);
}
```

---

## 🟡 High Priority Issues

### 3. No Rate Limiting on Auth Endpoints

**File:** `apps/backend/src/app/auth/auth.resolver.ts`

```typescript
// ❌ No rate limiting - vulnerable to brute force
@Mutation(() => AuthResponse)
async signIn(@Args('input') input: SignInInput) { ... }

@Mutation(() => AuthResponse)
async signUp(@Args('input') input: SignUpInput) { ... }

@Mutation(() => AuthResponse)
async requestPasswordReset(@Args('email') email: string) { ... }
```

**Impact:**
- Brute force password attacks
- Account enumeration
- DoS via signup spam

**Fix:**
```typescript
import { ThrottlerModule, Throttle } from '@nestjs/throttler';

// In app.module.ts
ThrottlerModule.forRoot([{
  name: 'auth',
  ttl: 60000,
  limit: 5,
}])

// In resolver
@Mutation(() => AuthResponse)
@UseGuards(GqlThrottlerGuard)
@Throttle({ auth: { limit: 5, ttl: 60000 } })
async signIn(@Args('input') input: SignInInput) { ... }
```

---

### 4. Payment Mutations Need Role Check

**File:** `apps/backend/src/app/payment/payment.resolver.ts`

```typescript
// ⚠️ Has auth guard but no role check
@UseGuards(GqlAuthGuard)
@Mutation(() => CaptureResult, { name: 'capturePayment' })
async capturePayment(@Args('paymentId') paymentId: string) { ... }

@UseGuards(GqlAuthGuard)
@Mutation(() => RefundResult, { name: 'refundPayment' })
async refundPayment(@Args('paymentId') paymentId: string) { ... }
```

**Impact:**
- Any authenticated user could capture/refund payments
- Financial fraud potential

**Fix:**
```typescript
@UseGuards(GqlAuthGuard, RolesGuard)
@Roles(Role.ADMIN, Role.SUPER_ADMIN)
@Mutation(() => CaptureResult)
async capturePayment(...) { ... }
```

---

## ✅ Good Security Patterns Found

### OrderResolver ✅
```typescript
// ✅ Proper ownership check
@Query(() => Order, { nullable: true })
@UseGuards(GqlAuthGuard)
async order(@Args('id') id: string, @CurrentUser() user?: User) {
  const order = await this.orderService.findById(id);
  const isAdmin = user.role === Role.ADMIN || user.role === Role.SUPER_ADMIN;
  if (isAdmin || order.userId === user.id) {
    return order;  // ✅ Only owner or admin
  }
  return null;
}

// ✅ Admin-only mutations
@Mutation(() => Order)
@UseGuards(GqlAuthGuard, RolesGuard)
@Roles(Role.ADMIN, Role.SUPER_ADMIN)
async updateOrderStatus(...) { ... }
```

### VisaProcessingResolver ✅
```typescript
// ✅ All mutations are admin-only
@UseGuards(GqlAuthGuard, RolesGuard)
@Roles(Role.ADMIN, Role.SUPER_ADMIN)
async createNational(...) { ... }
```

---

## 📊 Security Checklist

| Resolver | Auth | Ownership | Admin-Only | Rate Limit |
|----------|------|-----------|------------|------------|
| UserResolver | ❌ | ❌ | ❌ | ❌ |
| PostResolver | ❌ | ❌ | ❌ | ❌ |
| AuthResolver | ✅ | N/A | N/A | ❌ |
| PaymentResolver | ✅ | ❌ | ❌ | ❌ |
| OrderResolver | ✅ | ✅ | ✅ | ✅ |
| VisaProcessingResolver | ✅ | N/A | ✅ | ✅ |
| VisaApplicationResolver | ✅ | ✅ | ✅ | ❌ |

---

## 🎯 Priority Fix Order

| # | Issue | Effort | Impact |
|---|-------|--------|--------|
| 1 | UserResolver queries | 30min | 🔴 Critical |
| 2 | PostResolver mutations | 30min | 🔴 Critical |
| 3 | Rate limiting on auth | 2h | 🟡 High |
| 4 | Payment role checks | 30min | 🟡 High |

**Total effort:** ~3.5 hours

---

## 🔧 Quick Fix Script

```bash
# Files to modify:
apps/backend/src/app/user/user.resolver.ts
apps/backend/src/app/post/post.resolver.ts
apps/backend/src/app/payment/payment.resolver.ts
apps/backend/src/app/auth/auth.resolver.ts
apps/backend/src/app/app.module.ts  # Add ThrottlerModule
```

---

*Next: [[review-04-code-quality]]*
