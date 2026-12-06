export function scoutDisplayWindow(start, end) {
 const epoch = value => {
  if (typeof value === 'number') return value;
  const time = value instanceof Date ? value.getTime() : typeof value === 'string' ? Date.parse(value) : NaN;
  return Math.floor(time / 1000);
 };
 const startsAt = epoch(start), endsAt = epoch(end);
 if (!Number.isSafeInteger(startsAt) || !Number.isSafeInteger(endsAt) ||
     startsAt < 1 || endsAt <= startsAt || endsAt > 0x7fffffff) return {};
 return {startsAt, endsAt};
}
