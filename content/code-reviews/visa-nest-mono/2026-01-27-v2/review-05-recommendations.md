# 🎯 Recommendations & Roadmap (v2)

**Status:** Post-28-commits review

---

## 📋 Executive Summary

### What's Improved Since v1
- ✅ New Order module with excellent CQRS pattern
- ✅ VisaProcessing module with proper admin guards
- ✅ Better separation of concerns
- ✅ Status history tracking

### What Still Needs Work
- ❌ UserResolver & PostResolver security
- ❌ Rate limiting
- ❌ Type safety (heavy `any` usage)
- ❌ Test coverage (0%)

---

## 🚨 Priority Action Items

### P0 - Critical Security (Today)

| # | Task | File | Effort |
|---|------|------|--------|
| 1 | Add auth guards to `users()` query | user.resolver.ts | 15min |
| 2 | Add auth + ownership to `user()` query | user.resolver.ts | 15min |
| 3 | Add auth to `createPost()` | post.resolver.ts | 10min |
| 4 | Add auth + ownership to `updatePost()` | post.resolver.ts | 15min |
| 5 | Add auth + ownership to `deletePost()` | post.resolver.ts | 15min |

**Total P0:** ~1 hour

---

### P1 - High Priority (This Week)

| # | Task | File | Effort |
|---|------|------|--------|
| 6 | Add role check to capturePayment | payment.resolver.ts | 15min |
| 7 | Add role check to refundPayment | payment.resolver.ts | 15min |
| 8 | Install @nestjs/throttler | package.json | 5min |
| 9 | Add ThrottlerModule | app.module.ts | 30min |
| 10 | Add rate limiting to signIn | auth.resolver.ts | 15min |
| 11 | Add rate limiting to signUp | auth.resolver.ts | 15min |
| 12 | Add rate limiting to requestPasswordReset | auth.resolver.ts | 15min |

**Total P1:** ~2 hours

---

### P2 - Medium Priority (Next Sprint)

| # | Task | Files | Effort |
|---|------|-------|--------|
| 13 | Add missing DB indexes | schema.prisma | 30min |
| 14 | Fix hard delete → soft delete | visa-processing.service.ts | 1h |
| 15 | Wrap status updates in transactions | order-command.service.ts | 1h |
| 16 | Refactor getVisaOptionsByNational | visa-processing.service.ts | 2h |
| 17 | Create type mapping functions | services | 4h |

**Total P2:** ~8.5 hours

---

### P3 - Technical Debt (Backlog)

| # | Task | Effort |
|---|------|--------|
| 18 | Enable noImplicitAny (gradual) | 8h |
| 19 | Add unit tests for services | 16h |
| 20 | Migrate array fields to relations | 8h |
| 21 | Add integration tests | 16h |
| 22 | Add API documentation (Swagger) | 4h |

**Total P3:** ~52 hours

---

## 📅 Suggested Timeline

```
Week 1: Security Hardening
├── Day 1: P0 fixes (auth guards)
├── Day 2: P1 fixes (rate limiting)
└── Day 3: Testing & verification

Week 2: Data Integrity
├── Day 1: Database indexes
├── Day 2: Transaction support
└── Day 3: Soft delete consistency

Week 3: Code Quality
├── Day 1-2: Type safety improvements
└── Day 3-5: Unit tests for critical paths
```

---

## ✅ Code Changes Checklist

### user.resolver.ts
```typescript
// Before
@Query(() => [User])
async users() { ... }

// After
@Query(() => [User])
@UseGuards(GqlAuthGuard, RolesGuard)
@Roles(Role.ADMIN, Role.SUPER_ADMIN)
async users() { ... }
```

### post.resolver.ts
```typescript
// Before
@Mutation(() => Post)
async createPost(@Args('input') input: PostCreateInput) { ... }

// After
@Mutation(() => Post)
@UseGuards(GqlAuthGuard)
async createPost(
  @Args('input') input: PostCreateInput,
  @CurrentUser() user: User
) { ... }
```

### payment.resolver.ts
```typescript
// Before
@UseGuards(GqlAuthGuard)
async capturePayment(...) { ... }

// After
@UseGuards(GqlAuthGuard, RolesGuard)
@Roles(Role.ADMIN, Role.SUPER_ADMIN)
async capturePayment(...) { ... }
```

### app.module.ts
```typescript
// Add
import { ThrottlerModule } from '@nestjs/throttler';

@Module({
  imports: [
    ThrottlerModule.forRoot([{
      name: 'default',
      ttl: 60000,
      limit: 100,
    }, {
      name: 'auth',
      ttl: 60000,
      limit: 5,
    }]),
    // ... existing imports
  ],
})
```

---

## 📊 Progress Tracking

### Health Score History

| Date | Security | Quality | Overall |
|------|----------|---------|---------|
| v1 (Jan 27) | 4/10 | 5/10 | 4.4/10 |
| v2 (Jan 27) | 5/10 | 5/10 | 5.2/10 |
| Target | 8/10 | 7/10 | 7.5/10 |

### After P0+P1 Fixes (Projected)

| Category | Current | Projected |
|----------|---------|-----------|
| Security | 5/10 | 8/10 |
| Quality | 5/10 | 5/10 |
| Overall | 5.2/10 | 6.5/10 |

---

## 🏆 Quick Wins (< 30 min each)

1. [ ] Add `@UseGuards(GqlAuthGuard, RolesGuard)` + `@Roles()` to users query
2. [ ] Add `@UseGuards(GqlAuthGuard)` to Post mutations
3. [ ] Add role check to payment capture/refund
4. [ ] Add index on `Session.expiresAt`
5. [ ] Install @nestjs/throttler

---

## 📚 Resources

- [NestJS Guards](https://docs.nestjs.com/guards)
- [NestJS Throttler](https://docs.nestjs.com/security/rate-limiting)
- [Prisma Transactions](https://www.prisma.io/docs/concepts/components/prisma-client/transactions)
- [GraphQL Security Best Practices](https://graphql.org/learn/authorization/)

---

## ⏭️ Next Review

Schedule another review after P0+P1 fixes are implemented to verify security improvements.

---

*Review completed: 2026-01-27 v2*
