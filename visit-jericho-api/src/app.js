const path = require('path');
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const notificationsRouter = require('./routes/notifications');
const healthRouter = require('./routes/health');
const authRouter = require('./routes/auth');
const adminRouter = require('./routes/admin');
const chatRouter = require('./routes/chat');
const weatherRouter = require('./routes/weather');
const vendorRouter = require('./routes/vendor');
const timeTravelRouter = require('./routes/timeTravel');
const favoritesRouter = require('./routes/favorites');
const studentRouter = require('./routes/student');
const guideRouter = require('./routes/guide');
const guideChatRouter = require('./routes/guideChat');
const supportChatRouter = require('./routes/supportChat');
const app = express();




const ordersRouter =
  require('./routes/orders');

const adminVendorVerificationRouter =
  require('./routes/adminVendorVerification');

const vendorVerificationRouter =
  require('./routes/vendorVerification');





const paymentsRouter =
  require('./routes/payments');
app.use(helmet());
app.use(cors());
app.use(express.json());



const customerOrderReviewsRoutes =
  require('./routes/customerOrderReviews');
  const vendorReviewsRoutes =
  require('./routes/vendorReviews');




  const customerShopReviewsRoutes =
  require('./routes/customerShopReviews');

app.use(
  '/uploads',
  express.static(path.join(__dirname, '../uploads'))
);

app.use(morgan('dev'));

app.use('/health', healthRouter);
app.use('/auth', authRouter);
app.use('/admin', adminRouter);
app.use('/chat', chatRouter);
app.use('/orders', ordersRouter);

app.use(
  '/vendor/verification',
  vendorVerificationRouter,
);
app.use('/vendor', vendorRouter);
app.use('/weather', weatherRouter);
app.use('/time-travel', timeTravelRouter);

app.use(
  '/admin/vendor-verifications',
  adminVendorVerificationRouter,
);
app.use('/notifications', notificationsRouter);















app.use(
  '/payments',
  paymentsRouter
);


app.use('/favorites', favoritesRouter);
app.use('/student', studentRouter);
app.use(
  '/vendor/reviews',
  vendorReviewsRoutes,
);

app.use(
  '/reviews',
  customerOrderReviewsRoutes,
);

app.use(
  '/reviews',
  customerShopReviewsRoutes,
);

app.use('/guide', guideRouter);
app.use('/guide-chat', guideChatRouter);
app.use('/support-chat', supportChatRouter);

app.get('/open-plan', (req, res) => {
  const params = new URLSearchParams();

  const slugs = String(req.query.slugs || '').trim();
  const routeId = String(req.query.routeId || '').trim();
  const title = String(req.query.title || '').trim();

  if (slugs) {
    params.set('slugs', slugs);
  }

  if (routeId) {
    params.set('routeId', routeId);
  }

  if (title) {
    params.set('title', title);
  }

  const query = params.toString();

  const deepLink =
    `visitjericho://app/planner${query ? `?${query}` : ''}`;

  const safeLink = deepLink
    .replaceAll('&', '&amp;')
    .replaceAll('"', '&quot;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

  res.type('html').send(`
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta
    http-equiv="refresh"
    content="0;url=${safeLink}"
  >
  <title>Open Visit Jericho</title>
</head>
<body>
  <h2>Opening Visit Jericho...</h2>
  <p>
    If the app does not open automatically,
    tap the link below.
  </p>

  <a href="${safeLink}">
    Open Visit Jericho
  </a>
</body>
</html>
  `);
});
app.get('/', (req, res) => {
  res.json({
    ok: true,
  });
});
















module.exports = app;