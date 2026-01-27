# 🔧 New Services Review (v2)

**Focus:** VisaProcessingService, OrderService

---

## 1. VisaProcessingService ✅ Good Structure

**File:** `libs/shared-service/src/lib/visa-processing/visa-processing.service.ts`  
**Lines:** 592

### Architecture

```
VisaProcessingService
├── Queries (Public)
│   ├── findAllVisas()
│   ├── findAllProcesses()
│   ├── findAllNationals()
│   ├── findGroupNationsByNationalId()
│   └── getVisaOptionsByNational()  ← Main query for step 1
│
└── Mutations (Admin CRUD)
    ├── Nationals: create/update/delete
    ├── Visas: create/update/delete
    ├── Processes: create/update/delete
    └── GroupNations: create/update/delete
```

### ✅ What's Good

1. **Clean separation of concerns**
2. **Proper soft delete filtering:**
```typescript
async findAllVisas(): Promise<Visa[]> {
  return this.prisma.visa.findMany({
    where: { deletedAt: null },  // ✅ Good
    orderBy: { createdAt: 'asc' },
  });
}
```

3. **Validation in createGroupNation:**
```typescript
// ✅ Prevents duplicate national assignments
if (input.nationalIds.length > 0) {
  const existing = await this.findGroupNationByNationalIds(input.nationalIds);
  if (existing) {
    throw new BadRequestException(
      `Nationals already assigned to another group (${existing.name})`
    );
  }
}
```

### ⚠️ Issues Found

#### Issue 1: N+1 Query Potential
```typescript
// In getVisaOptionsByNational
const nationalNames = await Promise.all(
  usedNationals.map(async (id) => {
    const national = await this.prisma.national.findUnique({ where: { id } });
    return national?.name || id;
  })
);
```

**Fix:**
```typescript
const nationals = await this.prisma.national.findMany({
  where: { id: { in: usedNationals } },
  select: { id: true, name: true },
});
const nameMap = new Map(nationals.map(n => [n.id, n.name]));
const nationalNames = usedNationals.map(id => nameMap.get(id) || id);
```

#### Issue 2: Hard Delete vs Soft Delete Inconsistency
```typescript
async deleteNational(id: string): Promise<boolean> {
  await this.prisma.national.delete({ where: { id } });  // ❌ Hard delete
  return true;
}
```

Should use soft delete:
```typescript
async deleteNational(id: string): Promise<boolean> {
  await this.prisma.national.update({
    where: { id },
    data: { deletedAt: new Date() },
  });
  return true;
}
```

---

## 2. OrderService ✅ Excellent Pattern

**File:** `libs/shared-service/src/lib/order/order.service.ts`

### Architecture (CQRS-lite)

```
OrderService (Orchestrator)
├── OrderQueryService  ← Read operations
└── OrderCommandService ← Write operations
```

### ✅ What's Good

1. **Clean CQRS separation:**
```typescript
@Injectable()
export class OrderService extends BaseService<...> {
  constructor(
    prisma: PrismaService,
    private readonly queryService: OrderQueryService,
    private readonly commandService: OrderCommandService,
  ) {}

  async findById(id: string) {
    return this.queryService.findById(id);  // ✅ Delegate
  }

  async updateStatus(id: string, status: OrderStatus) {
    return this.commandService.updateStatus(id, status);  // ✅ Delegate
  }
}
```

2. **Meaningful status methods:**
```typescript
async markAsPaid(id: string, changedById?: string)
async markAsCompleted(id: string, changedById?: string)
async cancel(id: string, changedById?: string)
```

---

## 3. OrderQueryService (499 lines)

### ✅ Good Patterns

1. **Reusable include object:**
```typescript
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

2. **Pagination helper:**
```typescript
async findMany(input: {
  page?: number;
  pageSize?: number;
  orderBy?: string;
  orderDir?: 'asc' | 'desc';
  status?: OrderStatus;
  search?: string;
})
```

---

## 4. OrderCommandService

### ✅ Status History Tracking

```typescript
async updateStatus(
  id: string,
  status: OrderStatus,
  changedById?: string,
  notes?: string,
): Promise<Order> {
  const order = await this.prisma.order.findUnique({ where: { id } });
  
  // ✅ Create history record
  await this.prisma.orderStatusHistory.create({
    data: {
      orderId: id,
      fromStatus: order.status,
      toStatus: status,
      changedById,
      notes,
    },
  });

  return this.prisma.order.update({
    where: { id },
    data: { status, ...timestamps },
  });
}
```

### ⚠️ Missing Transaction

```typescript
// Should wrap in transaction
async updateStatus(...) {
  return this.prisma.$transaction(async (tx) => {
    await tx.orderStatusHistory.create({ ... });
    return tx.order.update({ ... });
  });
}
```

---

## 📊 Services Health Score

| Service | Score | Notes |
|---------|-------|-------|
| VisaProcessingService | 🟢 7/10 | Good, minor N+1 issues |
| OrderService | 🟢 8/10 | Excellent CQRS pattern |
| OrderQueryService | 🟢 8/10 | Clean, reusable |
| OrderCommandService | 🟡 7/10 | Needs transactions |

**Overall: 🟢 7.5/10**

---

*Next: [[review-03-security-audit]]*
