# 🔍 Code Review: Schema Design (Prisma)

**Project:** visa-nest-mono  
**File:** `libs/prisma-schema/prisma/schema.prisma`  
**Date:** 2025-01-27  
**Reviewer:** Claude (Deep Review Mode)

---

## 📋 Executive Summary

Schema thiết kế tổng thể **khá tốt** với nhiều best practices được áp dụng. Tuy nhiên có một số vấn đề cần cải thiện về indexes, data types, và normalization.

---

## 1. User Model

### 🟡 Warning: Missing Indexes

```prisma
model User {
  id               String   @id @default(cuid())
  name             String?
  phone            String?  // ⚠️ Không có index!
  email            String   @unique
  // ...
}
```

**Issue:** Field `phone` không có index nhưng có thể được dùng để search.

**Suggestion:**
```prisma
model User {
  // ...
  phone            String?
  
  @@index([phone])  // 👈 Add index cho phone lookup
  @@map("users")
}
```

### 🟢 Info: Good Practice - Soft Relations

Các relations như `uploadedMedia`, `createdServices` được đặt tên rõ ràng với relation names. Tốt!

---

## 2. Session & Account Models (Better Auth)

### 🟢 Info: Correct Better Auth Schema

Schema tuân thủ đúng Better Auth requirements. Token có unique constraint, expiresAt được track.

### 🟡 Warning: Session Cleanup

```prisma
model Session {
  expiresAt DateTime
  // ...
}
```

**Issue:** Không có index trên `expiresAt` để clean up expired sessions efficiently.

**Suggestion:**
```prisma
model Session {
  // ...
  @@index([expiresAt])  // 👈 For cleanup cron jobs
  @@map("sessions")
}
```

---

## 3. Post Model

### 🟡 Warning: Missing Full-Text Search Index

```prisma
model Post {
  title           String
  description     String?
  content         String?  // ⚠️ Large text, no search optimization
  // ...
}
```

**Issue:** `title`, `description` có thể cần full-text search cho blog functionality.

**Suggestion (PostgreSQL):**
```sql
-- Migration: Add full-text search
CREATE INDEX posts_search_idx ON posts 
USING GIN (to_tsvector('english', coalesce(title, '') || ' ' || coalesce(description, '')));
```

### 🔴 Critical: Potential N+1 on Relations

```prisma
model Post {
  postCategories PostCategory[] @relation("post_to_post_category")
  tags           PostTag[]      @relation("post_to_post_tag")
}
```

**Issue:** Many-to-many relations không có explicit join table, Prisma sẽ tự tạo implicit join tables. Điều này ok nhưng không control được indexes trên join tables.

**Suggestion:** Consider explicit join tables nếu cần fine-tune performance:
```prisma
model PostToCategory {
  postId     String
  categoryId String
  post       Post         @relation(fields: [postId], references: [id])
  category   PostCategory @relation(fields: [categoryId], references: [id])
  
  @@id([postId, categoryId])
  @@index([categoryId])  // 👈 For "posts by category" queries
  @@map("post_to_category")
}
```

---

## 4. Media Model

### 🟢 Info: Well-Designed

```prisma
model Media {
  fileKey  String    @unique  // ✅ Good - storage key unique
  type     MediaType          // ✅ Good - enum
  // ...
  @@index([type])             // ✅ Good - indexed
  @@index([folder])           // ✅ Good - indexed
}
```

### 🟡 Warning: Missing Composite Index

**Issue:** Queries thường filter by `type` + `visibility` cùng lúc.

**Suggestion:**
```prisma
model Media {
  // ...
  @@index([type, visibility])  // 👈 Composite index cho common query pattern
}
```

---

## 5. Service Model

### 🟡 Warning: Decimal Precision

```prisma
model Service {
  basePrice Decimal @db.Decimal(10, 2)
  currency  String  @default("VND")
}
```

**Issue:** Currency "VND" không có decimal places (đơn vị nhỏ nhất là 1 đồng), nhưng schema cho phép 2 decimal places. Inconsistent.

**Suggestion:**
```prisma
model Service {
  basePrice     Decimal @db.Decimal(15, 2)  // 👈 Increase precision for large amounts
  currency      String  @default("USD")     // 👈 USD as default (API consistency)
  displayPrice  Decimal? @db.Decimal(15, 0) // 👈 Optional: VND display (no decimals)
}
```

### 🟡 Warning: Missing Index on deletedAt

```prisma
model Service {
  deletedAt DateTime? // Soft delete
  // ...
}
```

**Issue:** Queries luôn filter `deletedAt IS NULL` nhưng không có index.

**Suggestion:**
```prisma
@@index([deletedAt])  // 👈 For soft-delete filtering
```

---

## 6. VisaApplication Model - **CRITICAL SECTION**

### 🔴 Critical: Queryable vs JSON Fields Inconsistency

```prisma
model VisaApplication {
  // Queryable Fields
  travelerNationality String
  passportNumber      String
  email               String
  
  // JSON Fields  
  travelers        Json  // Array with similar data!
  travelerInfo     Json? // DEPRECATED
  passportInfo     Json? // DEPRECATED
}
```

**Issues:**
1. **Data Duplication:** `travelers` JSON array contains same data as queryable fields
2. **DEPRECATED fields vẫn tồn tại:** `travelerInfo`, `passportInfo` should be removed
3. **JSON không validate được:** Có thể chứa malformed data

**Suggestion - Short term:**
```prisma
model VisaApplication {
  // ... keep queryable fields
  
  // Remove deprecated after migration
  // travelerInfo     Json? @deprecated  // 👈 Drop in next migration
  // passportInfo     Json? @deprecated
  
  // Add JSON validation at application level
  travelers        Json  // Schema: TravelerSchema[]
}
```

**Suggestion - Long term:** Normalize travelers:
```prisma
model Traveler {
  id              String          @id @default(cuid())
  applicationId   String
  application     VisaApplication @relation(fields: [applicationId], references: [id])
  
  isMainApplicant Boolean         @default(false)
  firstName       String
  lastName        String
  nationality     String
  passportNumber  String
  passportExpiry  DateTime
  // ...
  
  @@index([applicationId])
  @@index([passportNumber])  // For duplicate detection
}
```

### 🟡 Warning: Missing Unique Constraint

```prisma
model VisaApplication {
  passportNumber      String  // ⚠️ Not unique!
}
```

**Issue:** Same passport có thể submit multiple applications - có thể là intended behavior cho renewal, nhưng cần composite unique để prevent duplicates trong cùng service.

**Suggestion:**
```prisma
@@unique([serviceId, passportNumber, arrivalDate])  // Prevent exact duplicates
```

### 🟡 Warning: Enum String Comparison in Code

```prisma
enum ApplicationStatus {
  DRAFT
  SUBMITTED
  // ...
}
```

**Issue:** Code service layer so sánh enum như string:
```typescript
// visa-application.service.ts line ~47
if (![ApplicationStatus.DRAFT as string, ...].includes(application.status as string)) {
```

Không cần cast, Prisma enums có thể so sánh trực tiếp.

---

## 7. Payment Models

### 🟢 Info: Good Design

```prisma
model PaymentTransaction {
  providerPaymentId  String  @unique  // ✅ Idempotency key
  // ...
  @@index([userId])
  @@index([status])
}
```

### 🟡 Warning: Missing Created At Index for Analytics

```prisma
model PaymentTransaction {
  createdAt DateTime @default(now())
  // ⚠️ No index on createdAt!
}
```

**Suggestion:**
```prisma
@@index([createdAt])          // For time-based reports
@@index([status, createdAt])  // For "recent failed payments" query
```

---

## 8. ApplicationDocument Model

### 🔴 Critical: Unique Constraint Issue

```prisma
model ApplicationDocument {
  mediaId String @unique
  // ...
}
```

**Issue:** `mediaId` là unique nhưng một Media có thể belong to multiple documents (e.g., same passport photo for multiple applications in a group).

**Current behavior:** Một media chỉ link được 1 document. Có thể gây lỗi khi upload cùng file cho nhiều travelers.

**Suggestion - If intended (1-to-1):** Keep as is, document the behavior.

**Suggestion - If need many-to-one:**
```prisma
model ApplicationDocument {
  mediaId String  // Remove @unique
  // ...
  
  @@index([mediaId])  // Add regular index instead
}
```

---

## 9. General Schema Issues

### 🟡 Warning: Inconsistent Soft Delete Pattern

Some models have `deletedAt`:
- ✅ Service
- ✅ VisaApplication
- ✅ Media

But these don't:
- ❌ Post
- ❌ User (Better Auth constraint)
- ❌ PaymentTransaction (probably intentional - audit)

**Recommendation:** Document which models support soft delete.

### 🟡 Warning: Missing Audit Fields on Some Models

```prisma
model ApplicationNote {
  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt
  // ✅ Has both
}

model ApplicationStatusHistory {
  createdAt DateTime @default(now())
  // ❌ Missing updatedAt - intentional for immutable history
}
```

**Recommendation:** Status history should be immutable (no updatedAt is correct). Document this decision.

---

## 📊 Index Recommendations Summary

| Model | Field(s) | Recommendation | Priority |
|-------|----------|----------------|----------|
| User | phone | Add index | Medium |
| Session | expiresAt | Add index | High |
| Service | deletedAt | Add index | High |
| Media | type + visibility | Composite index | Medium |
| PaymentTransaction | createdAt | Add index | Medium |
| VisaApplication | serviceId + passportNumber + arrivalDate | Unique constraint | High |

---

## 🎯 Action Items

### High Priority
1. [ ] Add index on `Session.expiresAt` for cleanup jobs
2. [ ] Add index on `Service.deletedAt` 
3. [ ] Remove deprecated `travelerInfo`, `passportInfo` fields
4. [ ] Add composite unique on VisaApplication to prevent duplicates

### Medium Priority
5. [ ] Add composite index on Media (type + visibility)
6. [ ] Add index on User.phone
7. [ ] Add index on PaymentTransaction.createdAt

### Low Priority (Long-term)
8. [ ] Consider normalizing `travelers` JSON to separate table
9. [ ] Add full-text search indexes for Post
10. [ ] Document soft-delete strategy per model

---

## ✅ What's Good

1. **Proper use of cuid()** for all IDs - good for distributed systems
2. **Consistent @@map naming** - snake_case table names
3. **Good index coverage** on frequently queried fields
4. **Proper cascade deletes** on user-related data
5. **Enum usage** for status fields
6. **Soft delete pattern** on critical models

