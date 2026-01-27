# 📊 Schema Design Review (v2)

**Focus:** New models added in 28 commits

---

## 🆕 New Models

### 1. Order Model ✅ Well Designed

```prisma
model Order {
  id                   String   @id @default(cuid())
  orderNumber          String   @unique  // ✅ Good: unique constraint
  status               OrderStatus @default(PENDING)
  
  // Relations
  userId               String
  serviceId            String?          // ✅ Optional - flexible
  applicationId        String? @unique  // ✅ 1:1 with VisaApplication
  paymentTransactionId String? @unique  // ✅ 1:1 with PaymentTransaction
  
  // Pricing
  quantity    Int      @default(1)
  unitPrice   Decimal  @db.Decimal(10, 2)  // ✅ Proper decimal for money
  totalAmount Decimal  @db.Decimal(10, 2)
  currency    String   @default("USD")
  
  // Timestamps  
  paidAt      DateTime?
  completedAt DateTime?
  cancelledAt DateTime?
  
  // Indexes ✅ Good coverage
  @@index([orderNumber])
  @@index([userId])
  @@index([status])
  @@index([createdAt])
}
```

**Verdict:** 👍 Solid design

---

### 2. Visa Processing Models

#### Visa Model
```prisma
model Visa {
  id          String   @id @default(cuid())
  name        String
  title       String?
  description String?
  thumbnail   String?
  price       Decimal  @db.Decimal(10, 2)  // ✅ Good
  currency    String   @default("USD")
  validDays   Int      @default(30)
  deletedAt   DateTime?  // ✅ Soft delete
}
```

#### Process Model
```prisma
model Process {
  id          String   @id @default(cuid())
  name        String
  price       Decimal  @db.Decimal(10, 2)
  days        Int      @default(7)  // Processing time
  deletedAt   DateTime?
}
```

#### National Model
```prisma
model National {
  id          String   @id @default(cuid())
  name        String   @unique  // ✅ Good
  code        String?           // Country code
  postIds     String[] @default([])  // ⚠️ Denormalized
  deletedAt   DateTime?
}
```

#### GroupNation Model (Many-to-Many Hub)
```prisma
model GroupNation {
  id          String   @id @default(cuid())
  name        String
  nationalIds String[] @default([])  // ⚠️ Array instead of relation
  visaIds     String[] @default([])  // ⚠️ Array instead of relation
  processIds  String[] @default([])  // ⚠️ Array instead of relation
  serviceIds  String[] @default([])  // ⚠️ Array instead of relation
  notification String?
  isActive    Boolean  @default(true)
}
```

---

## ⚠️ Design Concerns

### 1. Denormalized Arrays vs Relations

**Current:**
```prisma
model GroupNation {
  nationalIds String[] @default([])
  visaIds     String[] @default([])
}
```

**Problem:**
- No referential integrity
- Can have orphaned IDs
- No cascade delete
- Manual sync required

**Recommended:**
```prisma
model GroupNation {
  id        String @id
  nationals GroupNationNational[]
  visas     GroupNationVisa[]
}

model GroupNationNational {
  groupNationId String
  nationalId    String
  groupNation   GroupNation @relation(...)
  national      National    @relation(...)
  @@id([groupNationId, nationalId])
}
```

**Impact:** Medium - Works but error-prone

---

### 2. Missing Indexes

| Model | Missing Index | Reason |
|-------|---------------|--------|
| Session | `expiresAt` | Cleanup queries |
| Visa | `deletedAt` | Soft delete filtering |
| Process | `deletedAt` | Soft delete filtering |
| National | `deletedAt` | Soft delete filtering |

**Fix:**
```prisma
model Session {
  // ...
  @@index([expiresAt])  // Add this
}
```

---

### 3. OrderStatusHistory ✅ Good Pattern

```prisma
model OrderStatusHistory {
  id          String      @id @default(cuid())
  orderId     String
  fromStatus  OrderStatus?
  toStatus    OrderStatus
  notes       String?
  changedById String?
  createdAt   DateTime    @default(now())
}
```

This is a **good pattern** for audit trails.

---

## 📊 Schema Health

| Aspect | Score | Notes |
|--------|-------|-------|
| Normalization | 🟡 6/10 | Array fields instead of relations |
| Indexes | 🟡 7/10 | Missing some soft-delete indexes |
| Constraints | 🟢 8/10 | Good unique constraints |
| Audit Trail | 🟢 9/10 | Good status history pattern |
| Money Handling | 🟢 9/10 | Proper Decimal type |

**Overall: 🟢 7.8/10**

---

## 🔧 Quick Fixes

1. **Add missing indexes:**
```sql
CREATE INDEX idx_session_expires ON sessions(expiresAt);
CREATE INDEX idx_visa_deleted ON visas(deletedAt);
```

2. **Consider migration to proper relations** (longer term)

---

*Next: [[review-02-new-services]]*
