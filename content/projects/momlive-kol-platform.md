---
title: "MomLive KOL Platform - Project Plan"
date: 2026-01-27
tags: [project, startup, livestream, ecommerce]
---

# 🍼 MomLive KOL Platform

> Platform Website cho KOL Mẹ Bỉm Sữa: Content + Shop + Livestream + AI

---

## 📋 Project Overview

### Vision
Xây dựng website "all-in-one" cho 1 KOL mẹ bỉm sữa, kết hợp:
- Personal branding
- Content marketing  
- E-commerce
- Live streaming
- AI assistance
- Community engagement

### Target Users
| User | Nhu cầu |
|------|---------|
| **Mẹ bỉm sữa** | Học hỏi, mua sắm, tương tác với KOL |
| **KOL** | Xây dựng thương hiệu, bán hàng, livestream |
| **Team Content** | Viết bài, quản lý nội dung |
| **Nhãn hàng** | Đưa sản phẩm lên platform |

---

## 🏗️ Features Breakdown

### 1. 🏠 Trang chủ (Homepage)

```
┌─────────────────────────────────────────────────────┐
│  [Logo]  [Blog] [Shop] [Live] [Lịch] [Điểm] [🔔]   │
├─────────────────────────────────────────────────────┤
│                                                     │
│  ┌─────────────────────────────────────────────┐   │
│  │     🔴 LIVE NOW - Click để xem!              │   │
│  │     "Tư vấn chọn sữa cho bé 6 tháng"        │   │
│  └─────────────────────────────────────────────┘   │
│                                                     │
│  👩 Giới thiệu KOL                                  │
│  ┌─────────┐                                       │
│  │  Avatar │  Tên KOL - Mẹ của 2 bé               │
│  │         │  "Chia sẻ hành trình làm mẹ..."      │
│  └─────────┘  [FB] [YT] [TikTok] [Insta]          │
│                                                     │
│  📱 Social Feed                                     │
│  ┌─────────┐ ┌─────────┐ ┌─────────┐              │
│  │ FB Post │ │ YT Vid  │ │ TikTok  │              │
│  │ Embed   │ │ Embed   │ │ Embed   │              │
│  └─────────┘ └─────────┘ └─────────┘              │
│                                                     │
│  📅 Lịch hoạt động tuần này                        │
│  • T2 20:00 - Live: Ăn dặm BLW                    │
│  • T4 15:00 - Live: Review bỉm                    │
│  • T6 21:00 - Q&A cùng mẹ                         │
│                                                     │
│  🔥 Sản phẩm hot                                   │
│  [Card] [Card] [Card] [Card]                       │
│                                                     │
│  📝 Bài viết mới                                   │
│  [Article] [Article] [Article]                     │
│                                                     │
└─────────────────────────────────────────────────────┘
```

**Features:**
- Hero banner với live status indicator
- KOL profile summary
- Social media embeds (FB, YT, TikTok, Instagram)
- Upcoming schedule widget
- Featured products carousel
- Latest blog posts
- AI Chatbot floating button

---

### 2. 📝 Blog / Kiến thức (Content Hub)

**Cho Team Content:**
- CMS để viết/edit bài
- Rich text editor (hình ảnh, video, table)
- Draft/Publish workflow
- SEO optimization tools
- Schedule post

**Cho User:**
- Categories: Mang thai, Sơ sinh, Ăn dặm, Dinh dưỡng, Review sản phẩm
- Search & Filter
- Related products trong bài (affiliate links)
- Comments & Reactions
- Share to social
- Bookmark/Save bài

**Cấu trúc bài viết:**
```
┌─────────────────────────────────────────┐
│ [Category Tag]           [Ngày đăng]   │
│                                         │
│ # Tiêu đề bài viết                     │
│                                         │
│ [Hình ảnh cover]                       │
│                                         │
│ Nội dung bài viết...                   │
│                                         │
│ 📦 Sản phẩm liên quan                  │
│ ┌─────┐ ┌─────┐ ┌─────┐               │
│ │ SP1 │ │ SP2 │ │ SP3 │               │
│ └─────┘ └─────┘ └─────┘               │
│                                         │
│ 💬 Bình luận (23)                      │
│ ┌─────────────────────────────────┐    │
│ │ User A: "Bài viết hay quá..."   │    │
│ └─────────────────────────────────┘    │
└─────────────────────────────────────────┘
```

---

### 3. 🛒 Shop (E-commerce)

**Cấu trúc sản phẩm:**
```
Products
├── Categories
│   ├── Sữa & Dinh dưỡng
│   ├── Bỉm & Tã
│   ├── Đồ dùng ăn dặm
│   ├── Quần áo
│   ├── Đồ chơi
│   └── Mẹ sau sinh
│
└── Brands
    ├── Merries
    ├── Meiji
    ├── Pigeon
    ├── Unimom
    └── ...
```

**Product Page:**
```
┌─────────────────────────────────────────────────────┐
│ ┌─────────────┐  Tên sản phẩm                      │
│ │             │  ⭐⭐⭐⭐⭐ (120 reviews)            │
│ │   Images    │                                     │
│ │   Gallery   │  💰 459.000đ  [̶5̶2̶0̶.̶0̶0̶0̶đ̶]           │
│ │             │                                     │
│ └─────────────┘  Thương hiệu: Meiji                │
│                  Phù hợp: Bé 1-3 tuổi              │
│                                                     │
│  Số lượng: [-] 1 [+]                               │
│                                                     │
│  [🛒 Thêm vào giỏ]  [⚡ Mua ngay]                  │
│  [🛍️ Mua trên Shopee]  ← Affiliate link           │
│                                                     │
│  ───────────────────────────────────────           │
│  📋 Mô tả sản phẩm                                 │
│  📊 Thông số                                       │
│  💬 Reviews từ các mẹ (120)                        │
│  🎬 Video review của KOL                           │
└─────────────────────────────────────────────────────┘
```

**Checkout Flow:**
1. Giỏ hàng → 2. Thông tin giao hàng → 3. Thanh toán → 4. Xác nhận

**Payment Options:**
- VNPay / MoMo / ZaloPay
- COD
- Chuyển khoản
- *(Optional)* Mua qua Shopee (affiliate)

---

### 4. 🔴 Livestream (Agora Integration)

**Live Types:**
| Type | Mô tả |
|------|-------|
| **Shopping Live** | Bán hàng, demo sản phẩm |
| **Tư vấn Live** | Q&A, tư vấn chăm con |
| **Class Live** | Dạy kỹ năng (ăn dặm, massage bé) |

**Live Interface:**
```
┌─────────────────────────────────────────────────────┐
│ ┌─────────────────────────────┐ ┌───────────────┐  │
│ │                             │ │ 💬 Live Chat  │  │
│ │                             │ │               │  │
│ │      VIDEO STREAM           │ │ User1: Chào! │  │
│ │      (Agora Player)         │ │ User2: ❤️     │  │
│ │                             │ │ User3: Giá?  │  │
│ │                             │ │               │  │
│ │  🔴 LIVE  👁️ 1.2k  ⏱️ 45:23 │ │ [Type msg...]│  │
│ └─────────────────────────────┘ └───────────────┘  │
│                                                     │
│ 🛒 Sản phẩm đang giới thiệu                        │
│ ┌─────────┐ ┌─────────┐ ┌─────────┐               │
│ │ SP1     │ │ SP2     │ │ SP3     │               │
│ │ 299k    │ │ 459k    │ │ 1.2tr   │               │
│ │[+Cart]  │ │[+Cart]  │ │[+Cart]  │               │
│ └─────────┘ └─────────┘ └─────────┘               │
│                                                     │
│ 🎁 Flash Deal: Còn 05:23 │ Voucher: LIVE50K        │
└─────────────────────────────────────────────────────┘
```

**Agora Features Used:**
- Video Broadcasting (1-to-many)
- Real-time Messaging (chat)
- Screen sharing (demo app)
- Recording (xem lại)
- Co-host (mời khách)

**After Live:**
- Auto-save recording
- Clip highlights
- Summary + product list gửi notification

---

### 5. 📅 Lịch & Thông báo

**Schedule Page:**
```
┌─────────────────────────────────────────┐
│ 📅 Tháng 1, 2026                        │
│ ◀️  [Tuần 4: 20/1 - 26/1]  ▶️           │
├─────────────────────────────────────────┤
│ T2  │ T3  │ T4  │ T5  │ T6  │ T7  │ CN │
├─────────────────────────────────────────┤
│     │     │ 🔴  │     │ 🔴  │ 🎉  │     │
│     │     │20:00│     │21:00│15:00│     │
└─────────────────────────────────────────┘

📌 Upcoming:
• T4 22/1 20:00 - Live Shopping: Đồ ăn dặm
  [🔔 Nhắc tôi] [📅 Add to Calendar]
  
• T6 24/1 21:00 - Q&A: Bé biếng ăn
  [🔔 Nhắc tôi] [📅 Add to Calendar]
```

**Notification System:**
- Web push notification
- Email reminder (trước 1h, 15p)
- In-app notification bell
- SMS (optional, cho VIP)

---

### 6. 🤖 AI Features

#### 6.1 AI Chatbot Assistant
```
┌─────────────────────────────────────┐
│ 🤖 MomBot                      [×] │
├─────────────────────────────────────┤
│                                     │
│ 👩 Con 8 tháng, muốn tập ăn dặm    │
│    BLW, nên mua gì?                │
│                                     │
│ 🤖 Với bé 8 tháng tập BLW, mẹ      │
│    cần:                            │
│    • Ghế ăn dặm có đai an toàn    │
│    • Khay ăn có vách chống đổ     │
│    • Yếm silicon có máng hứng     │
│                                     │
│    📦 Gợi ý sản phẩm:              │
│    [Ghế Mastela - 890k]            │
│    [Khay chia 3 ngăn - 150k]       │
│                                     │
│    📝 Bài viết liên quan:          │
│    [BLW cho người mới bắt đầu]     │
│                                     │
│ [Type your question...]       [→]  │
└─────────────────────────────────────┘
```

#### 6.2 AI Product Recommendation
- Based on: tuổi con, lịch sử mua, sở thích
- "Mẹ ơi, con sắp 6 tháng rồi, đây là các đồ ăn dặm phù hợp!"

#### 6.3 AI Content Suggestions (cho Team)
- Gợi ý topic trending
- SEO keywords
- Optimal posting time

#### 6.4 AI Live Assistant
- Real-time product detection khi KOL nhắc
- Auto-generate product cards
- Answer FAQs in chat khi KOL bận

---

### 7. 🎮 Gamification - Mom Points

**Earning Points:**
| Hành động | Điểm |
|-----------|------|
| Đăng ký tài khoản | +100 |
| Điểm danh hàng ngày | +10 |
| Xem live 10 phút | +20 |
| Mua hàng (10k = 1 điểm) | +varies |
| Review sản phẩm | +50 |
| Share bài viết | +20 |
| Refer bạn mới | +200 |

**Spending Points:**
| Reward | Điểm cần |
|--------|----------|
| Voucher 20k | 500 điểm |
| Voucher 50k | 1000 điểm |
| Free shipping | 300 điểm |
| Quà tặng exclusive | 2000 điểm |
| 1-1 call với KOL (15p) | 5000 điểm |

**Levels & Badges:**
```
🥚 Mẹ Mới (0-500 điểm)
   └─ Welcome badge
   
🐣 Mẹ Chăm Chỉ (500-2000 điểm)
   └─ Early Bird badge
   └─ 5% extra points
   
🐥 Mẹ Pro (2000-5000 điểm)
   └─ Live VIP seat
   └─ 10% extra points
   
👑 Mẹ VIP (5000+ điểm)
   └─ Priority support
   └─ Exclusive deals
   └─ 15% extra points
```

---

## 🛠️ Tech Stack

### Frontend
```
Next.js 14 (App Router)
├── TypeScript
├── Tailwind CSS
├── Shadcn/ui (components)
├── Zustand (state management)
├── React Query (data fetching)
├── Agora Web SDK (livestream)
└── PWA support
```

### Backend
```
NestJS
├── TypeScript
├── Prisma ORM
├── PostgreSQL (main DB)
├── Redis (cache, sessions)
├── BullMQ (job queue)
├── Agora Server SDK
└── OpenAI API / Claude API (AI)
```

### Infrastructure
```
Vercel (Frontend)
├── Edge functions
└── Image optimization

Railway / Render (Backend)
├── Auto-scaling
└── Managed PostgreSQL

Cloudflare
├── CDN
├── DDoS protection
└── R2 Storage (media)

Agora.io
├── Video streaming
├── Real-time messaging
└── Recording
```

---

## 📊 Database Schema (Simplified)

```prisma
// Users & Auth
model User {
  id            String   @id
  email         String   @unique
  phone         String?
  name          String
  avatar        String?
  role          Role     @default(USER)
  points        Int      @default(0)
  level         Level    @default(NEW)
  
  // Relations
  orders        Order[]
  reviews       Review[]
  comments      Comment[]
  notifications Notification[]
  watchHistory  WatchHistory[]
}

// Products & Shop
model Product {
  id          String   @id
  name        String
  slug        String   @unique
  description String
  price       Decimal
  salePrice   Decimal?
  images      String[]
  
  // Relations
  brand       Brand    @relation
  category    Category @relation
  reviews     Review[]
  orderItems  OrderItem[]
}

model Order {
  id          String   @id
  status      OrderStatus
  total       Decimal
  
  // Relations
  user        User     @relation
  items       OrderItem[]
  payment     Payment?
}

// Content
model Article {
  id          String   @id
  title       String
  slug        String   @unique
  content     String   // Rich text / MDX
  excerpt     String
  coverImage  String
  status      PostStatus
  publishedAt DateTime?
  
  // Relations
  author      User     @relation
  category    Category @relation
  comments    Comment[]
  products    Product[] // Related products
}

// Livestream
model LiveSession {
  id          String   @id
  title       String
  description String
  type        LiveType
  status      LiveStatus
  scheduledAt DateTime
  startedAt   DateTime?
  endedAt     DateTime?
  recordingUrl String?
  
  // Agora
  channelName String
  
  // Relations
  products    Product[] // Featured products
  viewers     WatchHistory[]
}

// Schedule
model Schedule {
  id          String   @id
  title       String
  description String?
  type        EventType
  startTime   DateTime
  endTime     DateTime?
  
  // Relations
  liveSession LiveSession?
}

// Points & Gamification
model PointTransaction {
  id          String   @id
  userId      String
  amount      Int
  type        PointType
  description String
  createdAt   DateTime @default(now())
}
```

---

## 📅 Development Timeline

### Phase 1: Foundation (4-6 tuần)
**Sprint 1-2: Setup & Core**
- [ ] Project setup (Next.js + NestJS)
- [ ] Database schema & Prisma
- [ ] Authentication (email, social login)
- [ ] Basic UI components
- [ ] Homepage layout

**Sprint 3-4: Content & Shop**
- [ ] CMS for blog posts
- [ ] Blog listing & detail pages
- [ ] Product catalog (categories, brands)
- [ ] Product detail page
- [ ] Shopping cart

### Phase 2: E-commerce (3-4 tuần)
**Sprint 5-6: Checkout & Orders**
- [ ] Checkout flow
- [ ] Payment integration (VNPay/MoMo)
- [ ] Order management
- [ ] User order history
- [ ] Admin dashboard (orders)

**Sprint 7: Shopee Integration**
- [ ] Shopee affiliate link generation
- [ ] Product sync (optional)
- [ ] Tracking & analytics

### Phase 3: Livestream (3-4 tuần)
**Sprint 8-9: Agora Integration**
- [ ] Agora account setup
- [ ] Live streaming player
- [ ] Live chat
- [ ] Product overlay in live
- [ ] Go-live flow for KOL

**Sprint 10: Schedule & Notifications**
- [ ] Schedule management
- [ ] Calendar view
- [ ] Push notifications
- [ ] Email reminders
- [ ] Live recording & replay

### Phase 4: AI & Gamification (3-4 tuần)
**Sprint 11-12: AI Features**
- [ ] AI Chatbot integration
- [ ] Product recommendations
- [ ] Content suggestions
- [ ] Live assistant (basic)

**Sprint 13: Gamification**
- [ ] Points system
- [ ] Levels & badges
- [ ] Rewards redemption
- [ ] Leaderboard

### Phase 5: Polish & Launch (2-3 tuần)
**Sprint 14-15: Final**
- [ ] Performance optimization
- [ ] SEO optimization
- [ ] Mobile responsiveness
- [ ] Testing & bug fixes
- [ ] Soft launch
- [ ] Marketing preparation

---

## 💰 Cost Estimation

### Development (One-time)
| Item | Cost |
|------|------|
| Frontend Dev (3-4 months) | $4,000 - $8,000 |
| Backend Dev (3-4 months) | $4,000 - $8,000 |
| UI/UX Design | $1,000 - $2,000 |
| **Total Dev** | **$9,000 - $18,000** |

*Nếu tự code hoặc có team: có thể giảm đáng kể*

### Monthly Operating
| Service | Cost/month |
|---------|------------|
| Vercel Pro | $20 |
| Railway/Render | $20-50 |
| PostgreSQL | $15-30 |
| Redis | $10-20 |
| Cloudflare Pro | $20 |
| **Agora** | $0-100* |
| OpenAI API | $20-50 |
| Email service | $10-20 |
| **Total Monthly** | **$115 - $310** |

*Agora: 10,000 free minutes/month, sau đó ~$0.99/1000 minutes*

### Optional
| Item | Cost |
|------|------|
| Domain (.vn) | ~$15/year |
| SSL | Free (Cloudflare) |
| SMS notifications | ~$0.03/SMS |

---

## 🚀 MVP Scope (Launch First)

### ✅ Must Have (MVP)
1. Homepage với KOL profile
2. Social embeds (FB, YT, TikTok)
3. Blog với CMS
4. Product catalog & detail
5. Shopping cart & checkout
6. Basic livestream (Agora)
7. Schedule page
8. User accounts

### ⏳ Nice to Have (Phase 2)
1. AI Chatbot
2. Points system
3. Shopee affiliate integration
4. Push notifications
5. Live recording/replay
6. Advanced AI features

### 🔮 Future
1. Mobile app
2. Multiple KOLs
3. Subscription/Membership
4. Advanced analytics
5. Influencer marketplace

---

## 📝 Next Steps

1. **Confirm scope** - MVP features OK?
2. **Design** - Wireframes & UI mockups
3. **Tech setup** - Repo, CI/CD, environments
4. **Sprint planning** - Break down tasks
5. **Start building!**

---

*Document created: 2026-01-27*
*Author: AI Assistant for Nix*
