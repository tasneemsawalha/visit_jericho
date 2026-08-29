const {
  applicationDefault,
  getApps,
  initializeApp,
} = require('firebase-admin/app');

const {
  getMessaging,
} = require('firebase-admin/messaging');

if (getApps().length === 0) {
  initializeApp({
    credential: applicationDefault(),
  });
}

module.exports = {
  getMessaging,
};