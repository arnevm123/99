--- Fidget.nvim status provider for 99.nvim
--- Each active request gets its own fidget progress handle, grouped under "99".

local Consts = require("99.consts")

--- @class _99.FidgetStatus
--- @field _99 _99.State
--- @field state "init" | "running"
--- @field interval number
--- @field handles table<string, ProgressHandle>
local FidgetStatus = {}
FidgetStatus.__index = FidgetStatus

--- @param _99 _99.State
--- @param opts _99.StatusWindow.Opts | nil
function FidgetStatus.new(_99, opts)
	opts = opts or {}
	return setmetatable({
		_99 = _99,
		state = "init",
		interval = opts.in_flight_interval or Consts.show_in_flight_requests_loop_time,
		handles = {},
	}, FidgetStatus)
end

function FidgetStatus:_run_loop()
	if self.state ~= "running" then return end

	vim.defer_fn(function() self:_run_loop() end, self.interval)

	local active = self._99.tracking:active()

	-- Count active requests by operation type
	local counts = {}
	for _, ctx in ipairs(active) do
		counts[ctx.operation] = (counts[ctx.operation] or 0) + 1
	end

	-- Finish handles for operations no longer active
	for op, handle in pairs(self.handles) do
		if not counts[op] then
			handle:finish()
			self.handles[op] = nil
		end
	end

	-- Create or update handles per operation type
	for operation, count in pairs(counts) do
		local count_msg = count > 1 and operation .. " (" .. count .. ")" or operation
		if not self.handles[operation] then
			self.handles[operation] = require("fidget.progress").handle.create({
				title = "",
				message = count_msg,
				lsp_client = { name = "99" },
			})
		else
			self.handles[operation].message = count_msg
		end
	end
end

function FidgetStatus:start()
	assert(self.state == "init", "FidgetStatus already running")
	self.state = "running"
	self:_run_loop()
end

function FidgetStatus:stop()
	self.state = "init"
	for _, handle in pairs(self.handles) do
		handle:finish()
	end
	self.handles = {}
end

return FidgetStatus
