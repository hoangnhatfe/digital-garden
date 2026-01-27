# 💎 Code Quality Review (v2)

**Focus:** Type safety, patterns, maintainability

---

## ⚠️ Type Safety Issues

### 1. Heavy `any` Usage

**VisaProcessingService:**
```typescript
// ❌ Excessive `as any` casts
async createNational(input: {...}): Promise<National> {
  const national = await this.prisma.national.create({
    data: { ... } as any,  // ❌
  });
  return national as any;  // ❌
}

async findAllVisas(): Promise<Visa[]> {
  const visas = await this.prisma.visa.findMany({ ... });
  return visas as any;  // ❌
}
```

**Count:** 40+ instances of `as any` in visa-processing.service.ts

**Why it's bad:**
- No compile-time type checking
- Bugs slip through
- Refactoring is risky

**Fix:**
```typescript
// Use proper types from Prisma
import { Visa as PrismaVisa } from '@prisma/client';
import { Visa } from '@libs/shared-model';

async findAllVisas(): Promise<Visa[]> {
  const visas = await this.prisma.visa.findMany({ ... });
  return visas.map(v => this.toVisaModel(v));
}

private toVisaModel(prismaVisa: PrismaVisa): Visa {
  return {
    ...prismaVisa,
    price: prismaVisa.price.toNumber(),
  };
}
```

---

### 2. Inconsistent Error Handling

**Pattern 1 - Throwing:**
```typescript
// In visa-processing.service.ts
async createGroupNation(input: {...}) {
  if (existing) {
    throw new BadRequestException('...');  // ✅ Good
  }
}
```

**Pattern 2 - Silent null:**
```typescript
// In same file
async findVisaById(id: string): Promise<Visa | null> {
  const visa = await this.prisma.visa.findUnique({ where: { id } });
  if (!visa || visa.deletedAt) {
    return null;  // ⚠️ Silent failure
  }
}
```

**Recommendation:** Be consistent - either throw or return null, document which.

---

## ✅ Good Patterns Found

### 1. CQRS-lite in OrderService

```typescript
// ✅ Excellent separation
@Injectable()
export class OrderService {
  constructor(
    private readonly queryService: OrderQueryService,
    private readonly commandService: OrderCommandService,
  ) {}

  // Delegates clearly
  findById(id) → queryService.findById(id)
  updateStatus(...) → commandService.updateStatus(...)
}
```

### 2. Reusable Include Objects

```typescript
// ✅ DRY pattern
private getOrderInclude() {
  return {
    user: { select: { id: true, name: true, email: true } },
    service: true,
    application: true,
    paymentTransaction: true,
    statusHistory: { orderBy: { createdAt: 'desc' } },
  };
}
```

### 3. Status History Pattern

```typescript
// ✅ Good audit trail
await this.prisma.orderStatusHistory.create({
  data: {
    orderId: id,
    fromStatus: order.status,
    toStatus: status,
    changedById,
    notes,
  },
});
```

---

## ⚠️ Code Smells

### 1. God Method - getVisaOptionsByNational

**Lines:** 50+ lines, does too much

```typescript
async getVisaOptionsByNational(nationalName: string) {
  // Find national
  // Get group nations
  // Extract visa IDs
  // Extract process IDs
  // Extract service IDs
  // Get visas
  // Get processes
  // Get services
  // Return everything
}
```

**Refactor to:**
```typescript
async getVisaOptionsByNational(nationalName: string) {
  const national = await this.findNationalByName(nationalName);
  if (!national) return this.emptyResponse();

  const groupNations = await this.findGroupNationsForNational(national.id);
  const ids = this.extractIdsFromGroupNations(groupNations);
  
  const [visas, processes, services] = await Promise.all([
    this.findVisasByIds(ids.visaIds),
    this.findProcessesByIds(ids.processIds),
    this.findServicesByIds(ids.serviceIds),
  ]);

  return { national, visas, processes, services, groupNations };
}
```

### 2. Hardcoded Strings

```typescript
// ❌ Magic strings
if (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN')

// ✅ Use enums
if ([Role.ADMIN, Role.SUPER_ADMIN].includes(user.role))
```

---

## 📊 Metrics

### Lines of Code (New Files)

| File | Lines | Complexity |
|------|-------|------------|
| visa-processing.service.ts | 592 | Medium |
| order-query.service.ts | 499 | Medium |
| order-command.service.ts | ~200 | Low |
| order.service.ts | 121 | Low |

### Type Safety Score

| Area | Score | Notes |
|------|-------|-------|
| Services | 🔴 4/10 | Heavy `any` usage |
| Resolvers | 🟡 6/10 | Better, some anys |
| Models | 🟢 8/10 | Generated, good |

---

## 📝 Recommendations

### Immediate
1. **Enable `noImplicitAny`** in tsconfig (gradual)
2. **Create mapping functions** instead of `as any`

### Short-term
3. **Extract constants** for role checks
4. **Add JSDoc** to public methods
5. **Break up god methods**

### Long-term
6. **Consider zod** for runtime validation
7. **Add unit tests** (0% currently)

---

## 📊 Code Quality Score

| Category | Score |
|----------|-------|
| Type Safety | 🔴 4/10 |
| Consistency | 🟡 6/10 |
| Patterns | 🟢 7/10 |
| Documentation | 🟡 5/10 |
| Testability | 🔴 3/10 |

**Overall: 🟡 5/10**

---

*Next: [[review-05-recommendations]]*
