importScripts("https://www.gstatic.com/firebasejs/7.20.0/firebase-app.js");
importScripts("https://www.gstatic.com/firebasejs/7.20.0/firebase-messaging.js");

firebase.initializeApp({
  apiKey: "AIzaSyC2RTotpY5TEIP67Uz_O_g4_7xQBvdl9qU",
  authDomain: "alatol-b8ba3.firebaseapp.com",
  projectId: "alatol-b8ba3",
  storageBucket: "alatol-b8ba3.firebasestorage.app",
  messagingSenderId: "69792730855",
  appId: "1:69792730855:web:2de1198e8d6d0777971c42",
  measurementId: "G-343TLPZ46K",
});

const messaging = firebase.messaging();

// Optional:
messaging.onBackgroundMessage((message) => {
  console.log("onBackgroundMessage", message);
});
