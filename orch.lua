-- orch.lua: run N Claude workers in parallel Rex tabs, wait for all, return results. See SKILL.md.
local tasks   = rex.args.tasks or error("args.tasks required", 0)
local timeout = rex.args.timeout or 1800
local claude  = rex.args.claude or "claude"
local flags   = rex.args.flags or (io.open(os.getenv("HOME") .. "/.claude/skills/rex-orchestrator/flags"):read("*a"):gsub("%s+$", ""))
local function sh(argv, cwd) return rex.exec(argv, { cwd = cwd }) end

local running = {}
for _, t in ipairs(tasks) do
  local dir = t.dir
  if t.worktree then -- <repo-parent>/<repo>-worktrees/<name>
    local top = sh({ "git", "rev-parse", "--show-toplevel" }, dir)
    if not top or not top.ok then error("not a git repo: " .. dir, 0) end
    local root = top.stdout:gsub("\n$", "")
    dir = root:match("^(.*)/[^/]+$") .. "/" .. root:match("[^/]+$") .. "-worktrees/" .. t.name
    local w = sh({ "git", "worktree", "add", "-b", t.name, dir }, root)
    if not w.ok then error("worktree " .. t.name .. ": " .. w.stderr, 0) end
  end
  local script = string.format('export PATH="$4"; cd "$1" && %s -p "$2" %s > "$3" 2>&1; rc=$?; cat "$3"; exit $rc', claude, flags)
  local of = os.tmpname()
  local w, err = rex.session.new_window{
    focus = false, window_label = t.name,
    layout = rex.layout.block{
      flavor = "com.superlogical.terminal.shell",
      options = {
        command = { "sh", "-c", script, "sh", dir, t.prompt, of, os.getenv("PATH") }, -- workers inherit the caller's PATH
        exit = { on_completion = false },
      },
    },
  }
  if err ~= nil then error(err, 0) end
  running[w.block_ids[1]] = { name = t.name, dir = dir, out = of }
end

-- ponytail: one shared deadline, not per-task timeouts
local deadline, results, left = os.time() + timeout, {}, #tasks
while left > 0 do
  local ev = rex.wait("terminal.child_exited", function(e) return running[e.block_id] ~= nil end, math.max(1, deadline - os.time()))
  if ev == nil then break end
  local r = running[ev.block_id]; running[ev.block_id] = nil; left = left - 1
  local f = io.open(r.out); local out = f and f:read("*a") or ""; if f then f:close() end
  os.remove(r.out); out = out:gsub("\27%[[%d;]*m", "")
  results[#results + 1] = { name = r.name, dir = r.dir, exit_code = ev.exit_code, output = out }
end
for _, r in pairs(running) do results[#results + 1] = { name = r.name, dir = r.dir, timeout = true } end
return results
