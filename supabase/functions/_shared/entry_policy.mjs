const buildHeader = "X-SAOMD-Client-Build";
const releaseBaseline = 61084;
const defaultEntryPolicy = {
  maintenance: false,
  minimum_build: releaseBaseline,
  update_url: "https://saomd-live.vercel.app/download?build=61084",
};

function maintenanceTimestamp(value) {
  if (typeof value !== "string") return undefined;
  const match = /^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(?:Z|[+-]\d{2}:\d{2})$/.exec(value);
  if (!match) return undefined;
  const wallTime = new Date(`${match[1]}Z`);
  if (!Number.isFinite(wallTime.getTime()) || wallTime.toISOString().slice(0, 19) !== match[1])
    return undefined;
  const seconds = Date.parse(value) / 1000;
  return seconds > 0 && Number.isSafeInteger(seconds) ? seconds : undefined;
}

export function entryPolicy(raw) {
  if (raw == null || raw === "") return { ...defaultEntryPolicy };
  const policy = JSON.parse(raw);
  if (!policy || typeof policy.maintenance !== "boolean" ||
      !Number.isInteger(policy.minimum_build) || policy.minimum_build < 0 ||
      policy.minimum_build > 2147483647) throw new Error("Invalid SAOMD_ENTRY_POLICY");
  const message = policy.message;
  if (message !== undefined && (typeof message !== "string" || message.length > 400))
    throw new Error("Invalid entry policy message");
  const update_message = policy.update_message;
  if (update_message !== undefined && (typeof update_message !== "string" || update_message.length > 400))
    throw new Error("Invalid update message");
  let update_url;
  if (policy.update_url !== undefined) {
    if (typeof policy.update_url !== "string" || policy.update_url.length > 500)
      throw new Error("Invalid update URL");
    const url = new URL(policy.update_url);
    if (url.protocol !== "https:" || !url.hostname || url.username || url.password)
      throw new Error("Invalid update URL");
    update_url = url.href;
  }
  if (policy.minimum_build > 0 && !update_url) throw new Error("Missing update URL");
  const start = maintenanceTimestamp(policy.maintenance_start);
  const end = maintenanceTimestamp(policy.maintenance_end);
  const maintenanceTime = start !== undefined && end !== undefined && end > start
    ? { maintenance_start_unix: start, maintenance_end_unix: end }
    : {};
  const now = Math.floor(Date.now() / 1000);
  const scheduled = policy.maintenance_scheduled === true && start !== undefined && end !== undefined &&
    start <= now && now < end;
  return { maintenance: policy.maintenance || scheduled,
    minimum_build: Math.max(releaseBaseline,policy.minimum_build),
    message, update_message, update_url:policy.minimum_build<releaseBaseline?defaultEntryPolicy.update_url:update_url,
    ...maintenanceTime };
}

export async function readEntryPolicy(sql, fallback) {
  const [saved] = await sql`select policy::text from saomd.event_panel_entry_policy where singleton`;
  return saved?.policy ?? fallback;
}

export function entryDecision(headers, raw) {
  const policy = entryPolicy(raw);
  const build = headers.get(buildHeader) ?? "";
  const version = /^[1-9][0-9]{0,9}$/.test(build) && Number(build) <= 2147483647 ? Number(build) : 0;
  if (policy.maintenance) return {
    status: 503, state: "maintenance",
    message: policy.message || "The game is undergoing maintenance. Please try again later.",
    maintenance_start_unix: policy.maintenance_start_unix,
    maintenance_end_unix: policy.maintenance_end_unix,
  };
  if (version < policy.minimum_build) return {
    status: 426, state: "update_required", minimum_build: policy.minimum_build,
    message: policy.update_message || "A new version is available. Install it to continue.",
    update_url: policy.update_url,
  };
  return { status: 200, state: "open" };
}
