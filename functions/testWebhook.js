// Custom mock test script for Midtrans webhook
const admin = require('firebase-admin');

// We mock the Firebase environment variables to initialize locally without credentials
process.env.FIREBASE_CONFIG = JSON.stringify({
    projectId: 'demo-eggtrackerpro',
});

try {
    admin.initializeApp({ projectId: 'demo-eggtrackerpro' });
} catch (e) {
    // App already initialized
}

// We dynamically require our function
const myFunctions = require('./index.js');

// Create a mock request object matching Midtrans Webhook structure
const req = {
    body: {
        order_id: "testuser123-1700000000",
        transaction_status: "capture",
        fraud_status: "accept",
        gross_amount: "49000",
        payment_type: "bank_transfer"
    }
};

// Create a mock response object
const res = {
    status: (code) => {
        console.log(`Response Status: ${code}`);
        return {
            send: (message) => console.log(`Response Message: ${message}`)
        };
    }
};

// Test webhook function (Bypassing signature check since we are mocking)
// In a real environment, the coreApi.transaction.notification will throw without real keys,
// so for this local test, you will see a network error from Midtrans due to dummy ServerKeys.
console.log("Simulating webhook call...");
myFunctions.midtransWebhook(req, res);
