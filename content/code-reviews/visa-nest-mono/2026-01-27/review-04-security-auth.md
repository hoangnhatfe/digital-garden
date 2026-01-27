# 🔍 Code Review: Security & Authentication

**Project:** visa-nest-mono  
**Date:** 2025-01-27  
**Reviewer:** Claude (Deep Review Mode)

---

## 📋 Executive Summary

Authentication sử dụng **Better Auth** - một thư viện tương đối mới. Implementation có foundation tốt nhưng có nhiều security concerns cần address, đặc biệt về authorization và sensitive data handling.

---

## 1. GqlAuthGuard - Core Authentication

**File:** `libs/shared-service/src/lib/guards/gql-auth.guard.ts`

### 🟢 Info: Simple and Effective

```typescript
@Injectable()
export class GqlAuthGuard implements CanActivate {
  async canActivate(context: ExecutionContext): Promise<boolean> {
    const ctx = GqlExecutionContext.create(context);
    const req = ctx.getContext().req;
    const session = await auth.api.getSession({ headers: req.headers });
    if (!session) {
      throw new UnauthorizedException('Unauthorized');
    }
    req.user = session.user;
    return true;
  }
}
```

**Good:**
- Uses Better Auth session validation
- Attaches user to request context
- Clear unauthorized response

### 🟡 Warning: No Session Caching

```typescript
const session = await auth.api.getSession({ headers: req.headers });
// ⚠️ Called for every authenticated request!
```

**Issue:** Every GraphQL query/mutation with `@UseGuards(GqlAuthGuard)` hits Better Auth API.

**Suggestion:** Cache session validation:
```typescript
@Injectable()
export class GqlAuthGuard implements CanActivate {
  constructor(private cacheManager: Cache) {}
  
  async canActivate(context: ExecutionContext): Promise<boolean> {
    const ctx = GqlExecutionContext.create(context);
    const req = ctx.getContext().req;
    const token = this.extractToken(req.headers);
    
    if (!token) {
      throw new UnauthorizedException('No token provided');
    }
    
    // Check cache first
    const cacheKey = `session:${token}`;
    let session = await this.cacheManager.get(cacheKey);
    
    if (!session) {
      session = await auth.api.getSession({ headers: req.headers });
      if (session) {
        // Cache for 5 minutes
        await this.cacheManager.set(cacheKey, session, 300000);
      }
    }
    
    if (!session) {
      throw new UnauthorizedException('Unauthorized');
    }
    
    req.user = session.user;
    return true;
  }
}
```

---

## 2. RolesGuard - Authorization

**File:** `libs/shared-service/src/lib/guards/roles.guard.ts`

### 🟡 Warning: Duplicate Session Fetch

```typescript
@Injectable()
export class RolesGuard implements CanActivate {
  async canActivate(context: ExecutionContext): Promise<boolean> {
    // ...
    // ⚠️ Fetches session AGAIN (GqlAuthGuard already did this)
    const session = await auth.api.getSession({ headers: req.headers });
    
    if (!session?.user) {
      throw new ForbiddenException('Authentication required');
    }
    // ...
  }
}
```

**Issue:** When using `@UseGuards(GqlAuthGuard, RolesGuard)`, session is fetched twice!

**Suggestion:** Trust the user from GqlAuthGuard:
```typescript
async canActivate(context: ExecutionContext): Promise<boolean> {
  const requiredRoles = this.reflector.getAllAndOverride<Role[]>(ROLES_KEY, [
    context.getHandler(),
    context.getClass(),
  ]);

  if (!requiredRoles) {
    return true;
  }

  const ctx = GqlExecutionContext.create(context);
  const req = ctx.getContext().req;
  
  // ✅ Trust user from GqlAuthGuard instead of fetching again
  const user = req.user as User;
  
  if (!user) {
    throw new ForbiddenException('Authentication required');
  }

  if (!user.role || !requiredRoles.includes(user.role as Role)) {
    throw new ForbiddenException(
      `Access denied. Required: ${requiredRoles.join(', ')}. Your role: ${user.role || 'none'}`
    );
  }

  return true;
}
```

### 🟢 Info: Good Role Decorator Pattern

```typescript
// roles.decorator.ts
export const Roles = (...roles: Role[]) => SetMetadata(ROLES_KEY, roles);
export const AdminOnly = () => Roles(Role.ADMIN, Role.SUPER_ADMIN);
export const ModeratorOrAdmin = () => Roles(Role.MODERATOR, Role.ADMIN, Role.SUPER_ADMIN);
```

**Good:** Clean decorator pattern for common role combinations.

---

## 3. AuthService - Authentication Logic

**File:** `libs/shared-service/src/lib/auth/auth.service.ts`

### 🔴 Critical: Verification Token Exposure

```typescript
// Line 99-126
async getVerificationUrl(email: string, callbackURL?: string) {
  // ...
  await auth.api.sendVerificationEmail({
    body: { email, callbackURL: ... }
  });
  
  const token = getLatestVerificationToken();  // ⚠️ What is this?
  
  const verificationUrl = `${baseUrl}?token=${token}&user_mail=${encodeURIComponent(email)}`;
  
  return {
    success: true,
    verificationUrl,  // ⚠️ Returning token to client!
    message: 'Verification URL generated successfully'
  };
}
```

**Issues:**
1. `getLatestVerificationToken()` - Unclear what this is, potential token leakage
2. Returning full verification URL to client - token should only be sent via email
3. Token could be intercepted if returned in API response

**Suggestion:**
```typescript
async sendVerificationEmail(email: string, callbackURL?: string) {
  const user = await this.userService.findByEmail(email);
  if (!user) throw new Error('User not found');
  if (user.emailVerified) throw new Error('Email already verified');
  
  // Let Better Auth send the email - don't return the token
  await auth.api.sendVerificationEmail({
    body: { email, callbackURL }
  });
  
  return { 
    success: true, 
    message: 'Verification email sent' 
  };
}
```

### 🟡 Warning: Error Message Info Leakage

```typescript
// Line 57
async sendPasswordResetEmail(email: string, redirectTo?: string) {
  const user = await this.userService.findByEmail(email);
  if (!user) {
    throw new Error('Email address not found in our system');
    // ⚠️ Reveals whether email exists!
  }
}
```

**Issue:** Confirms email existence - useful for attackers.

**Suggestion:**
```typescript
async sendPasswordResetEmail(email: string, redirectTo?: string) {
  try {
    const user = await this.userService.findByEmail(email);
    if (user) {
      await auth.api.requestPasswordReset({
        body: { email, ...(redirectTo ? { redirectTo } : {}) }
      });
    }
    // Always return success - don't reveal if email exists
    return { success: true, message: 'If email exists, reset link will be sent' };
  } catch (error) {
    this.logger.error('Password reset error', error);
    return { success: true, message: 'If email exists, reset link will be sent' };
  }
}
```

### 🟡 Warning: No Password Complexity Validation

```typescript
async signUp(email: string, password: string, name?: string, phone?: string) {
  const body: any = { email, password };
  // ⚠️ No password validation!
  return auth.api.signUpEmail({ body });
}
```

**Suggestion:**
```typescript
private validatePassword(password: string): void {
  const MIN_LENGTH = 8;
  const hasUppercase = /[A-Z]/.test(password);
  const hasLowercase = /[a-z]/.test(password);
  const hasNumber = /[0-9]/.test(password);
  const hasSpecial = /[!@#$%^&*(),.?":{}|<>]/.test(password);
  
  const errors: string[] = [];
  
  if (password.length < MIN_LENGTH) {
    errors.push(`Password must be at least ${MIN_LENGTH} characters`);
  }
  if (!hasUppercase) errors.push('Password must contain uppercase letter');
  if (!hasLowercase) errors.push('Password must contain lowercase letter');
  if (!hasNumber) errors.push('Password must contain number');
  if (!hasSpecial) errors.push('Password must contain special character');
  
  if (errors.length > 0) {
    throw new BadRequestException(errors.join('. '));
  }
}

async signUp(email: string, password: string, ...) {
  this.validatePassword(password);
  // ...
}
```

---

## 4. AuthResolver - Endpoint Security

**File:** `apps/backend/src/app/auth/auth.resolver.ts`

### 🔴 Critical: No Rate Limiting

```typescript
@Mutation(() => AuthResponse)
async signIn(@Args('input') input: SignInInput, ...) {
  // ⚠️ Can be called unlimited times!
}

@Mutation(() => AuthResponse)
async requestPasswordReset(@Args('email') email: string, ...) {
  // ⚠️ Can be called unlimited times - email bombing!
}
```

**Issue:** 
- Brute force attacks on login
- Password reset spam/bombing

**Suggestion:** Add throttling:
```typescript
// In main.ts
import { ThrottlerModule, ThrottlerGuard } from '@nestjs/throttler';

@Module({
  imports: [
    ThrottlerModule.forRoot([
      {
        ttl: 60000, // 1 minute
        limit: 10,  // 10 requests
      },
    ]),
  ],
})
export class AppModule {}

// In auth.resolver.ts
@Mutation(() => AuthResponse)
@UseGuards(ThrottlerGuard)
@Throttle({ default: { limit: 5, ttl: 60000 } }) // 5 login attempts per minute
async signIn(...) { ... }

@Mutation(() => AuthResponse)
@Throttle({ default: { limit: 3, ttl: 300000 } }) // 3 reset requests per 5 minutes
async requestPasswordReset(...) { ... }
```

### 🟡 Warning: Error Logging Inconsistency

```typescript
// Line 28
console.error("SignUp error:", error);  // console.error

// Line 41
console.error("SignIn error:", error);  // console.error

// Line 102
console.error("UpdateProfile error:", error);  // console.error
```

**Issue:** Using `console.error` instead of NestJS Logger.

**Suggestion:**
```typescript
@Resolver()
export class AuthResolver {
  private readonly logger = new Logger(AuthResolver.name);
  
  @Mutation(() => AuthResponse)
  async signUp(...) {
    try {
      // ...
    } catch (error) {
      this.logger.error('SignUp failed', { email: input.email, error: error.message });
      return { success: false, error: 'Registration failed' };
    }
  }
}
```

---

## 5. Sensitive Data Handling

### 🔴 Critical: Stripe Customer ID in User Model

**File:** `libs/prisma-schema/prisma/schema.prisma`

```prisma
model User {
  // ...
  stripeCustomerId String?  @unique
  // ⚠️ Exposed in GraphQL by default!
}
```

**Issue:** If User is exposed via GraphQL, Stripe customer ID could be leaked.

**Suggestion - Option 1: Hide in GraphQL model:**
```typescript
// user.model.ts (GraphQL)
@ObjectType()
export class User {
  @Field()
  id: string;
  
  @Field()
  email: string;
  
  // DON'T include stripeCustomerId!
  
  @HideField() // or just don't add @Field decorator
  stripeCustomerId?: string;
}
```

**Suggestion - Option 2: Separate DTO:**
```typescript
@ObjectType()
export class PublicUser {
  @Field()
  id: string;
  
  @Field()
  name?: string;
  
  // Only safe fields
}

@ObjectType()
export class AdminUser extends PublicUser {
  @Field()
  email: string;
  
  @Field()
  stripeCustomerId?: string; // Only visible to admins
}
```

### 🟡 Warning: Password in Account Model

```prisma
model Account {
  // ...
  password  String?  // ⚠️ Hashed password stored here
}
```

**This is correct** for Better Auth, but ensure:
1. Password is never returned in queries
2. Account model is not exposed via GraphQL

### 🟡 Warning: Session Token in Logs

```typescript
// In multiple places
return {
  success: true,
  user: result.user,
  token: result.token,  // ⚠️ Token returned to client
};
```

**Issue:** Session tokens in responses could be logged by intermediaries.

**Suggestions:**
1. Use HTTP-only cookies instead of bearer tokens
2. If using bearer tokens, ensure HTTPS only
3. Don't log responses containing tokens

---

## 6. Document Access Control

**File:** `libs/shared-service/src/lib/visa-application/application-document.service.ts`

### 🟢 Info: Good Private Document Pattern

```typescript
// Documents are private by default
const uploadResult = await this.uploadService.uploadFile({
  // ...
  acl: 'private',  // ✅ Private ACL
});

const media = await this.prisma.media.create({
  data: {
    // ...
    visibility: MediaVisibility.PRIVATE,  // ✅ Private visibility
  },
});
```

### 🟢 Info: Good Presigned URL Pattern

```typescript
async getDocumentPresignedUrl(
  documentId: string,
  userId: string,
  userRole: Role,
  expiresIn: number = 3600  // 1 hour
): Promise<{ url: string; expiresIn: number }> {
  // Check permission first
  const document = await this.getDocument(documentId, userId, userRole);
  // Then generate URL
  const result = await this.uploadService.getPresignedUrl({...});
  return { url: result.url, expiresIn };
}
```

**Good:** Permission check before generating presigned URL.

### 🟡 Warning: Presigned URL Duration

```typescript
expiresIn: number = 3600  // 1 hour default
```

**Consider:** 1 hour might be too long for sensitive documents. Consider:
- 15 minutes for highly sensitive docs
- 1 hour for general documents
- Shorter for one-time downloads

---

## 7. Payment Security

**File:** `apps/backend/src/app/payment/payment-webhook.controller.ts`

### 🟢 Info: Webhook Signature Verification

```typescript
// Stripe webhooks are verified via signature
const verification = await handler.verifySignature(payload);
if (!verification.ok) {
  // Reject unverified webhooks
}
```

**Good:** Proper webhook verification.

### 🟡 Warning: No HTTPS Enforcement

```typescript
// No explicit HTTPS check in payment endpoints
```

**Suggestion:** Ensure HTTPS for all payment-related endpoints:
```typescript
// In main.ts or middleware
if (process.env.NODE_ENV === 'production') {
  app.use((req, res, next) => {
    if (req.headers['x-forwarded-proto'] !== 'https') {
      return res.redirect(301, `https://${req.headers.host}${req.url}`);
    }
    next();
  });
}
```

---

## 8. Security Headers

### 🔴 Critical: Missing Security Headers

No evidence of security headers configuration found.

**Suggestion - Add Helmet middleware:**
```typescript
// main.ts
import helmet from 'helmet';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);
  
  app.use(helmet({
    contentSecurityPolicy: {
      directives: {
        defaultSrc: ["'self'"],
        styleSrc: ["'self'", "'unsafe-inline'"],
        imgSrc: ["'self'", "data:", "https:"],
        scriptSrc: ["'self'"],
      },
    },
    hsts: {
      maxAge: 31536000,
      includeSubDomains: true,
    },
    referrerPolicy: { policy: 'strict-origin-when-cross-origin' },
  }));
  
  // ...
}
```

---

## 9. CORS Configuration

### 🟡 Warning: Potentially Open CORS

Check if CORS is properly configured. Common mistake:
```typescript
// ❌ Don't do this in production
app.enableCors();  // Allows all origins!

// ✅ Do this instead
app.enableCors({
  origin: [
    'https://yourdomain.com',
    'https://admin.yourdomain.com',
  ],
  credentials: true,
  methods: ['GET', 'POST', 'OPTIONS'],
});
```

---

## 📊 Security Checklist

| Category | Status | Issue |
|----------|--------|-------|
| Authentication | 🟡 | Session caching needed |
| Authorization | 🟡 | Duplicate session fetch |
| Rate Limiting | 🔴 | Not implemented |
| Password Policy | 🔴 | No validation |
| Error Messages | 🟡 | Info leakage |
| Sensitive Data | 🟡 | Stripe ID exposure risk |
| Document Access | 🟢 | Good |
| Payment Security | 🟢 | Webhook verification good |
| Security Headers | 🔴 | Missing |
| CORS | ❓ | Needs verification |

---

## 🎯 Action Items

### Critical (Immediate)
1. [ ] Add rate limiting to auth endpoints
2. [ ] Implement password complexity validation
3. [ ] Add security headers (Helmet)
4. [ ] Remove verification token from API response
5. [ ] Fix email existence leakage in password reset

### High Priority
6. [ ] Add session caching to reduce auth API calls
7. [ ] Fix duplicate session fetch in RolesGuard
8. [ ] Hide stripeCustomerId from GraphQL
9. [ ] Verify CORS configuration

### Medium Priority
10. [ ] Enforce HTTPS in production
11. [ ] Replace console.error with Logger
12. [ ] Review presigned URL expiration times
13. [ ] Add account lockout after failed attempts

### Low Priority
14. [ ] Implement refresh token rotation
15. [ ] Add audit logging for sensitive operations
16. [ ] Implement IP-based blocking for suspicious activity

---

## ✅ What's Good

1. **Better Auth integration** - Modern auth library
2. **Role-based access control** - Clean decorator pattern
3. **Document privacy** - Private by default, presigned URLs
4. **Webhook verification** - Stripe signatures verified
5. **Guards pattern** - Consistent use of NestJS guards
6. **Password hashing** - Handled by Better Auth (bcrypt)

---

## 📚 Security Best Practices Checklist

```markdown
### Authentication
- [ ] Use HTTPS everywhere
- [ ] Implement rate limiting
- [ ] Use secure session storage
- [ ] Implement account lockout
- [ ] Log authentication events

### Authorization
- [ ] Implement RBAC
- [ ] Validate permissions server-side
- [ ] Use principle of least privilege
- [ ] Audit authorization failures

### Data Protection
- [ ] Encrypt sensitive data at rest
- [ ] Use secure connections (TLS)
- [ ] Mask sensitive data in logs
- [ ] Implement proper key management

### Input Validation
- [ ] Validate all inputs
- [ ] Sanitize output
- [ ] Use parameterized queries (Prisma handles)
- [ ] Limit file upload sizes

### Error Handling
- [ ] Don't expose internal errors
- [ ] Log errors securely
- [ ] Use generic error messages
- [ ] Implement proper exception handling
```

