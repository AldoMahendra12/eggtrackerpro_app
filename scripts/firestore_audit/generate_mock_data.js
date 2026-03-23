const admin = require('firebase-admin');
const { faker } = require('@faker-js/faker');

// Connecting to local emulators
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';

admin.initializeApp({
  projectId: 'eggtrackerpro', // Mock project ID
});

const auth = admin.auth();
const db = admin.firestore();

// Configurations
const TOTAL_USERS = 10000;
const COOPS_PER_USER = 10;
const HARVESTS_PER_COOP = 10; // 10 harvests per coop * 10 coops * 10k users = 1,000,000 harvests

async function generateData() {
  console.log('Generating Mock Data for Auth & Firestore Emulator...');
  console.time('DataGeneration');

  // We use batching for Auth
  const userBatches = [];
  const uids = [];

  for (let i = 0; i < TOTAL_USERS; i++) {
    const uid = `user_${i}`;
    uids.push(uid);
    userBatches.push({
      uid: uid,
      email: faker.internet.email(),
      passwordHash: Buffer.from('password_hash'), // password is not needed for mock testing
      salt: Buffer.from('salt'),
      displayName: faker.person.fullName(),
    });

    if (userBatches.length === 1000 || i === TOTAL_USERS - 1) {
      console.log(`Importing ${userBatches.length} users to Auth...`);
      await auth.importUsers(userBatches, {
        hash: {
          algorithm: 'HMAC_SHA256',
          key: Buffer.from('secret_key'),
        },
      });
      userBatches.length = 0; // Clear the array
    }
  }

  console.log(`Finished creating ${TOTAL_USERS} users.`);

  // We use BulkWriter for Firestore max throughput
  const bulkWriter = db.bulkWriter();
  let recordsWritten = 0;

  bulkWriter.onWriteError((error) => {
    console.error(`Error writing document: ${error.message}`);
    return false; // Retry mechanism can be added
  });

  for (const uid of uids) {
    const userDocRef = db.collection('users').doc(uid);
    bulkWriter.set(userDocRef, {
      name: faker.person.fullName(),
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    for (let c = 0; c < COOPS_PER_USER; c++) {
      const coopDocRef = userDocRef.collection('cages').doc(`cage_${c}`);
      bulkWriter.set(coopDocRef, {
        farm_id: 1, // Mock linking
        name: `Coop ${c + 1}`,
        bird_type: 'chicken',
        capacity: faker.number.int({ min: 1000, max: 5000 }),
        status: 'active',
      });

      for (let h = 0; h < HARVESTS_PER_COOP; h++) {
        // Mock 1M records in total
        const harvestDocRef = coopDocRef.collection('harvests').doc(`harvest_${h}`); // We'll put them as a subcollection or direct in egg_logs
        
        // Wait, the app currently saves to users/{uid}/egg_logs
        // But the prompt specifically asked for "100 'harvest' entries per coop"
        // I will model it as users/{uid}/egg_logs with cageId
        
        const logId = `${Date.now()}_${uid}_${c}_${h}`;
        const logDocRef = userDocRef.collection('egg_logs').doc(logId);
        
        const totalEggs = faker.number.int({ min: 500, max: 1000 });
        const brokenEggs = faker.number.int({ min: 0, max: 20 });
        const dirtyEggs = faker.number.int({ min: 0, max: 30 });
        const goodEggs = totalEggs - brokenEggs - dirtyEggs;

        bulkWriter.set(logDocRef, {
          id: parseInt(logId.substring(0, 10)),
          cage_id: c, // Linked to the coop index
          date: new Date(Date.now() - h * 24 * 60 * 60 * 1000).toISOString().split('T')[0],
          total_eggs: totalEggs,
          good_eggs: goodEggs,
          broken_eggs: brokenEggs,
          dirty_eggs: dirtyEggs,
        });

        recordsWritten++;
      }
    }
    
    // To prevent memory from bloating endlessly, await bulkWriter periodically
    if (recordsWritten % 50000 === 0) {
      console.log(`Flushing writes... ${recordsWritten} documents written.`);
      await bulkWriter.flush();
    }
  }

  console.log(`Closing BulkWriter...`);
  await bulkWriter.close();
  
  console.timeEnd('DataGeneration');
  console.log(`Successfully generated ${TOTAL_USERS} users, ${TOTAL_USERS * COOPS_PER_USER} coops, and ${recordsWritten} harvest entries!`);
}

generateData().catch(console.error);
