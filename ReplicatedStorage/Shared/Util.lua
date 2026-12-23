
local TweenService = game:GetService("TweenService")

local Util = {}

function Util.shuffle<T>(items: {T}): {T}
	for index = #items, 2, -1 do
		local swapIndex = math.random(1, index)
		items[index], items[swapIndex] = items[swapIndex], items[index]
	end
	return items
end

function Util.pickRandom<T>(items: {T}): T?
	if #items == 0 then
		return nil
	end
	return items[math.random(1, #items)]
end

function Util.sample<T>(items: {T}, count: number): {T}
	local pool = table.clone(items)
	Util.shuffle(pool)

	local requested = math.max(0, math.floor(count))
	local result: {T} = {}
	local take = math.min(requested, #pool)
	for index = 1, take do
		result[index] = pool[index]
	end
	return result
end

function Util.formatTime(seconds: number): string
	local wholeSeconds = math.max(0, math.floor(seconds))
	local minutes = math.floor(wholeSeconds / 60)
	local remainder = wholeSeconds % 60
	return string.format("%02d:%02d", minutes, remainder)
end

function Util.deepCopy<T>(value: T): T
	local visited: {[any]: any} = {}

	local function copy(item: any): any
		if type(item) ~= "table" then
			return item
		end

		local priorCopy = visited[item]
		if priorCopy then
			return priorCopy
		end

		local result = {}
		visited[item] = result
		for key, child in pairs(item) do
			result[copy(key)] = copy(child)
		end
		return setmetatable(result, getmetatable(item))
	end

	return copy(value) :: T
end

function Util.clamp(value: number, minimum: number, maximum: number): number
	assert(minimum <= maximum, "clamp minimum must be less than or equal to maximum")
	return math.max(minimum, math.min(maximum, value))
end

function Util.waitUntil(predicate: () -> boolean, timeout: number): boolean
	local startedAt = os.clock()
	local duration = math.max(0, timeout)

	while true do
		if predicate() then
			return true
		end
		if os.clock() - startedAt >= duration then
			return false
		end
		task.wait()
	end
end

function Util.createTween(
	instance: Instance,
	duration: number,
	goals: {[string]: any},
	easingStyle: Enum.EasingStyle?,
	easingDirection: Enum.EasingDirection?
): Tween
	local info = TweenInfo.new(
		math.max(0, duration),
		easingStyle or Enum.EasingStyle.Quad,
		easingDirection or Enum.EasingDirection.Out
	)
	return TweenService:Create(instance, info, goals)
end

function Util.playTween(
	instance: Instance,
	duration: number,
	goals: {[string]: any},
	easingStyle: Enum.EasingStyle?,
	easingDirection: Enum.EasingDirection?
): Tween
	local tween = Util.createTween(instance, duration, goals, easingStyle, easingDirection)
	tween:Play()
	return tween
end

function Util.tweenAndWait(
	instance: Instance,
	duration: number,
	goals: {[string]: any},
	easingStyle: Enum.EasingStyle?,
	easingDirection: Enum.EasingDirection?
): Enum.PlaybackState
	local tween = Util.playTween(instance, duration, goals, easingStyle, easingDirection)
	return tween.Completed:Wait()
end

function Util.cancelTween(tween: Tween?)
	if tween then
		tween:Cancel()
	end
end

function Util.RateLimiter(minInterval: number): any
	local interval = math.max(0, minInterval)
	local lastAllowedAt: {[any]: number} = {}
	local limiter: any = {}

	limiter.Allow = function(first: any, second: any): boolean
		local key = if second ~= nil then second else first
		if key == nil then
			return false
		end

		local now = os.clock()
		local previous = lastAllowedAt[key]
		if previous ~= nil and now - previous < interval then
			return false
		end
		lastAllowedAt[key] = now
		return true
	end

	limiter.Clear = function(first: any, second: any)
		local key = if second ~= nil then second else first
		if key ~= nil then
			lastAllowedAt[key] = nil
		end
	end

	return limiter
end

return Util
