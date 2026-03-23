const admin = require('firebase-admin');

// Connecting to local emulator
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';

admin.initializeApp({
    projectId: 'eggtrackerpro',
});

const db = admin.firestore();

// Configurations
const CONCURRENT_USERS = 50;
const QUERY_LIMIT = 20;

async function runPerformanceAudit() {
    console.log(`Starting Performance Audit simulating ${CONCURRENT_USERS} concurrent users...`);
    console.time('TotalAuditTime');

    let totalLatency = 0;
    const metrics = {
        min: Infinity,
        max: 0,
        failures: 0,
    };

    // We'll pick 50 random user UIDs out of our 10,000
    const promises = [];
    for (let i = 0; i < CONCURRENT_USERS; i++) {
        promises.push(new Promise(async (resolve) => {
            const randomUserId = Math.floor(Math.random() * 10000);
            const uid = `user_${randomUserId}`;

            const startTime = process.hrtime();
            try {
                // Querying the latest 20 harvests for this user
                const snapshot = await db.collection('users')
                    .doc(uid)
                    .collection('egg_logs')
                    .orderBy('date', 'desc')
                    .limit(QUERY_LIMIT)
                    .get();

                const diff = process.hrtime(startTime);
                const latencyMs = (diff[0] * 1000) + (diff[1] / 1000000); // ms

                totalLatency += latencyMs;
                if (latencyMs < metrics.min) metrics.min = latencyMs;
                if (latencyMs > metrics.max) metrics.max = latencyMs;

                resolve();
            } catch (error) {
                console.error(`Query failed for ${uid}:`, error.message);
                metrics.failures++;
                resolve();
            }
        }));
    }

    await Promise.all(promises);

    console.timeEnd('TotalAuditTime');

    const avgLatency = totalLatency / (CONCURRENT_USERS - metrics.failures);

    console.log('\n--- PERFORMANCE AUDIT RESULTS ---');
    console.log(`Concurrent Users Simulated: ${CONCURRENT_USERS}`);
    console.log(`Records Retrieved per User: ${QUERY_LIMIT}`);
    console.log(`Average Latency: ${avgLatency.toFixed(2)} ms`);
    console.log(`Min Latency: ${metrics.min.toFixed(2)} ms`);
    console.log(`Max Latency: ${metrics.max.toFixed(2)} ms`);
    console.log(`Failed Queries: ${metrics.failures}`);
    console.log('---------------------------------');
}

runPerformanceAudit().catch(console.error);
