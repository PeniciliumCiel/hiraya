import assert from 'node:assert/strict';

// The fixed endpoints and credentials are for HIRAYA's local demo project.
const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const documents = 'projects/demo-hiraya/databases/(default)/documents';
const firestore = `http://127.0.0.1:8080/v1/${documents}`;
const accounts = [
  {
    email: 'student@hiraya.test', password: 'Hiraya-Student-2026!',
    profileId: 'local-student', name: 'Local Student', role: 'student',
  },
  {
    email: 'instructor@hiraya.test', password: 'Hiraya-Instructor-2026!',
    profileId: 'local-instructor', name: 'Local Instructor', role: 'instructor',
  },
];

async function request(url, { method = 'GET', token, body } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const response = await fetch(url, {
    method, headers, body: body === undefined ? undefined : JSON.stringify(body),
  });
  const data = await response.json();
  return { status: response.status, data };
}

function requireOk(result, description) {
  if (result.status !== 200) {
    throw new Error(`${description} failed (${result.status}, ${result.data.error?.status ?? 'Auth emulator'}).`);
  }
  return result.data;
}

function authRequest(action, account) {
  return request(`${auth}/accounts:${action}?key=demo-api-key`, {
    method: 'POST',
    body: { email: account.email, password: account.password, returnSecureToken: true },
  });
}

function write(path, data, create = false) {
  const fields = Object.fromEntries(Object.entries(data).map(([field, value]) => [
    field,
    value instanceof Date ? { timestampValue: value.toISOString() } :
      typeof value === 'boolean' ? { booleanValue: value } : { stringValue: value },
  ]));
  return {
    update: { name: `${documents}/${path}`, fields },
    ...(create ? { currentDocument: { exists: false } } : { updateMask: { fieldPaths: Object.keys(data) } }),
  };
}

async function commit(writes) {
  return requireOk(await request(`${firestore}:commit`, {
    method: 'POST', token: 'owner', body: { writes },
  }), 'Writing local Firestore fixtures');
}

for (const account of accounts) {
  const created = await authRequest('signUp', account);
  if (created.status !== 200 && created.data.error?.message !== 'EMAIL_EXISTS') {
    requireOk(created, `Creating ${account.email}`);
  }
  const session = await authRequest('signInWithPassword', account);
  if (session.status !== 200) {
    throw new Error(`Could not sign in as ${account.email}. If you changed this local account's password, restore it or delete that emulator account and rerun the seed.`);
  }
  const { localId: uid, idToken } = session.data;
  await commit([
    write(`authProfiles/${uid}`, { profileId: account.profileId }),
    write(`users/${account.profileId}`, {
      role: account.role, name: account.name, department: 'Local demo', active: true,
    }),
  ]);
  const link = requireOk(await request(`${firestore}/authProfiles/${uid}`, { token: idToken }), 'Reading UID link');
  const profile = requireOk(await request(`${firestore}/users/${account.profileId}`, { token: idToken }), 'Reading profile');
  assert.equal(link.fields.profileId.stringValue, account.profileId);
  assert.equal(profile.fields.role.stringValue, account.role);
  console.log(`Verified local ${account.role}: ${account.email}`);
}

const today = new Date();
const nextDay = new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1, 10);
while (nextDay.getDay() === 0 || nextDay.getDay() === 6) nextDay.setDate(nextDay.getDate() + 1);
for (const minutes of [0, 30]) {
  const start = new Date(nextDay.getTime() + minutes * 60_000);
  const path = `slots/local-instructor-${start.toISOString().replace(/[^0-9]/g, '')}`;
  const slot = await request(`${firestore}/${path}`, { token: 'owner' });
  if (slot.status === 404) {
    await commit([write(path, {
      instructorId: 'local-instructor', start, end: new Date(start.getTime() + 30 * 60_000),
      isLocked: false, inQueue: false,
    }, true)]);
  } else {
    requireOk(slot, 'Checking local instructor slot');
  }
}
console.log('Local booking slots are ready. Existing reservations were preserved.');
