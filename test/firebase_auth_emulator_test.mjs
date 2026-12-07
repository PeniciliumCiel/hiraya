import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';

// Fixed loopback endpoints and a demo-only project. Never targets live data.
const project = 'demo-hiraya';
const authBase = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const documents = `projects/${project}/databases/(default)/documents`;
const dataBase = `http://127.0.0.1:8080/v1/${documents}`;
const suffix = randomBytes(5).toString('hex');
const password = randomBytes(16).toString('hex');
const start = new Date(Date.now() + 2 * 86400000);
const end = new Date(start.getTime() + 1800000);

async function request(url, { method = 'GET', token, body } = {}, status = 200) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const response = await fetch(url, {
    method, headers, body: body === undefined ? undefined : JSON.stringify(body),
  });
  const result = await response.json();
  assert.ok([status].flat().includes(response.status),
    `Expected HTTP ${status}, got ${response.status} (${result.error?.status ?? 'OK'}) for ${method} ${new URL(url).pathname.split('/').at(-1)}`);
  return result;
}

function auth(action, body, status) {
  return request(`${authBase}/accounts:${action}?key=demo-api-key`, { method: 'POST', body }, status);
}

function fields(data) {
  return Object.fromEntries(Object.entries(data).map(([key, value]) => [key,
    value === null ? { nullValue: null } :
    value instanceof Date ? { timestampValue: value.toISOString() } :
    typeof value === 'boolean' ? { booleanValue: value } :
    typeof value === 'number' ? { integerValue: String(value) } :
    typeof value === 'string' ? { stringValue: value } : { mapValue: { fields: fields(value) } },
  ]));
}

function write(path, values, mask) {
  return {
    update: { name: `${documents}/${path}`, fields: fields(values) },
    ...(mask ? { updateMask: { fieldPaths: mask } } : {}),
  };
}

function commit(token, writes, status) {
  return request(`${dataBase}:commit`, { method: 'POST', token, body: { writes } }, status);
}

function read(token, path, status) {
  return request(`${dataBase}/${path}`, { token }, status);
}

function query(token, collectionId, fieldPath, value) {
  return request(`${dataBase}:runQuery`, {
    method: 'POST', token,
    body: { structuredQuery: {
      from: [{ collectionId }],
      where: { fieldFilter: { field: { fieldPath }, op: 'EQUAL', value: { stringValue: value } } },
    } },
  });
}

async function provision(label, role) {
  const email = `${label}-${suffix}@example.test`;
  const id = `profile-${label}-${suffix}`;
  const { localId: uid } = await auth('signUp', { email, password, returnSecureToken: true });
  assert.notEqual(uid, id);
  if (role) {
    await commit('owner', [
      write(`authProfiles/${uid}`, { profileId: id }),
      write(`users/${id}`, { name: label, department: 'Test', role, active: true }),
    ]);
  }
  return { uid, id, email, role };
}

async function signIn(account) {
  const session = await auth('signInWithPassword', { email: account.email, password, returnSecureToken: true });
  assert.equal(session.localId, account.uid);
  return session.idToken;
}

const student = await provision('student', 'student');
const stranger = await provision('other-student', 'student');
const instructor = await provision('instructor', 'instructor');
const admin = await provision('admin', 'admin');
const unlinked = await provision('unlinked', null);
await auth('signInWithPassword', { email: student.email, password: 'wrong-password', returnSecureToken: true }, 400);
await auth('sendOobCode', { requestType: 'PASSWORD_RESET', email: student.email });
await read(await signIn(unlinked), `authProfiles/${unlinked.uid}`, 404);
await read(null, 'users', 403);

for (const account of [student, instructor, admin]) {
  const token = await signIn(account);
  const link = await read(token, `authProfiles/${account.uid}`);
  assert.equal(link.fields.profileId.stringValue, account.id);
  const profile = await read(token, `users/${account.id}`);
  assert.equal(profile.fields.role.stringValue, account.role);
}

const studentToken = await signIn(student);
const instructorToken = await signIn(instructor);
const strangerToken = await signIn(stranger);
await commit(studentToken, [write(`users/${student.id}`, { role: 'instructor' }, ['role'])], 403);
await commit(instructorToken, [write(`users/${instructor.id}`, { role: 'admin' }, ['role'])], 403);
await commit(studentToken, [write(`authProfiles/${student.uid}`, { profileId: admin.id })], 403);
await read(studentToken, `authProfiles/${admin.uid}`, 403);

const bookingId = `booking-${suffix}`;
const slotId = `slot-${suffix}`;
const replacementId = `replacement-${suffix}`;
const slotData = { instructorId: instructor.id, start, end, isLocked: false, inQueue: false };
await commit(instructorToken, [
  write(`slots/${slotId}`, slotData),
  write(`slots/${replacementId}`, { ...slotData, start: end, end: new Date(end.getTime() + 1800000) }),
  write(`users/${instructor.id}`, { availabilityRevision: 1 }, ['availabilityRevision']),
]);
await read(strangerToken, `slots/${slotId}`);

function updateSlot(id, isLocked, inQueue) {
  return write(`slots/${id}`, { bookingId, isLocked, inQueue }, ['bookingId', 'isLocked', 'inQueue']);
}

function updateBooking(values) {
  return write(`bookings/${bookingId}`, values, Object.keys(values));
}

function notify(key, userId) {
  return write(`notifications/${key}-${suffix}`, {
    bookingId, userId, message: 'Local test update', createdAt: new Date(), read: false,
  });
}

await commit(studentToken, [
  updateSlot(slotId, true, true),
  write(`bookings/${bookingId}`, {
    studentId: student.id, instructorId: instructor.id, slotId,
    topic: 'Private test topic', fileName: null, status: 'pending',
    statusBeforeCancel: 'confirmed', createdAt: new Date(),
  }),
  notify('request', instructor.id),
  notify('receipt', student.id),
]);
assert.equal((await read(strangerToken, `slots/${slotId}`)).fields.inQueue.booleanValue, true);
await read(strangerToken, `bookings/${bookingId}`, 403);
await read(strangerToken, `notifications/receipt-${suffix}`, 403);
await commit(strangerToken, [updateSlot(slotId, false, false)], 403);
await commit(studentToken, [updateBooking({ status: 'confirmed' })], 403);
await commit(studentToken, [notify('spoof', instructor.id)], 403);

const inbox = await query(await signIn(instructor), 'bookings', 'instructorId', instructor.id);
assert.ok(inbox.some(({ document }) => document?.name.endsWith(`/bookings/${bookingId}`)));
await commit(instructorToken, [updateBooking({ status: 'confirmed' }), notify('decision', student.id)]);
const reopened = await read(await signIn(student), `bookings/${bookingId}`);
assert.equal(reopened.fields.status.stringValue, 'confirmed');
assert.equal((await read(studentToken, `notifications/decision-${suffix}`)).fields.read.booleanValue, false);
await commit(studentToken, [write(`notifications/decision-${suffix}`, { read: true }, ['read'])]);

await commit(studentToken, [
  updateSlot(replacementId, true, false),
  updateBooking({
    status: 'changeRequested', statusBeforeChange: 'confirmed', changeRequestedBy: student.id,
    changeReason: 'A scheduling conflict', proposedSlotId: replacementId,
  }),
  notify('proposed', instructor.id),
]);
await commit(instructorToken, [
  updateSlot(slotId, false, false), updateSlot(replacementId, true, true),
  updateBooking({ status: 'confirmed', slotId: replacementId, changeRequestedBy: null, changeReason: null, proposedSlotId: null }),
  notify('moved', student.id),
]);
await commit(instructorToken, [updateSlot(replacementId, true, false), updateBooking({ status: 'completed' })]);
assert.equal((await read(studentToken, `bookings/${bookingId}`)).fields.status.stringValue, 'completed');

console.log('Auth and Firestore emulator checks passed for role linking, reset, access, booking, approval, rescheduling, and completion.');
