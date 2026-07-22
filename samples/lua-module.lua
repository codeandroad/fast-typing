local Counter = {}
Counter.__index = Counter

function Counter.new(start)
  return setmetatable({ value = start or 0 }, Counter)
end

function Counter:increment(amount)
  self.value = self.value + (amount or 1)
  return self.value
end

function Counter:reset()
  self.value = 0
end

return Counter
