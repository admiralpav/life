using FileIO, Images, ProgressBars

struct Rule
  b::Vector{Bool}
  s::Vector{Bool}
end

mutable struct gamestate
  alivegrid::Matrix{Bool}
  stategrid::Matrix{UInt8}
  round::Int64
  rules::Vector{Bool}
end

r = Rule([false,false,false,true,false,false,false,false,false], [false,false,true,true,false,false,false,false,false,]) # rule 224

function state2byte(alive::Bool, neighbors::UInt8)::UInt8
  return neighbors << 1 | alive
end

function buildstatetable(r::Rule)::Vector{Bool}
  d=fill(false,18)
  ruledata = [r.b, r.s]
  for alive in [true,false]
    for neighbors::UInt8 in 0:8
      d[state2byte(alive, neighbors)+1] = ruledata[alive + 1][neighbors + 1]
    end
  end
  return d
end

@inline function safeindex(i::Int64, l::Int64)
  if i < 1
    return i + l
  elseif i > l
    return i - l
  else
    return i
  end
end

@inline function getneighbors(grid::Matrix{Bool}, loc::Int)::UInt8
    s = stride(grid, 2)
    l = length(grid)
    @inbounds return UInt8(
        grid[safeindex(loc-s-1, l)] +
        grid[safeindex(loc-s,   l)] +
        grid[safeindex(loc-s+1, l)] +
        grid[safeindex(loc-1,   l)] +
        grid[safeindex(loc+1,   l)] +
        grid[safeindex(loc+s-1, l)] +
        grid[safeindex(loc+s,   l)] +
        grid[safeindex(loc+s+1, l)]
    )
end

function getcellstate(grid::Matrix{Bool}, cell::Int64)::UInt8
  return state2byte(grid[cell], getneighbors(grid, cell))
end

function updatedcell(state::UInt8, table::Vector{Bool})
  return @inbounds table[state+1]
end

function runiteration!(game::gamestate)
  game.round += 1
  indices = eachindex(game.alivegrid)
   @inbounds Threads.@threads for idx in indices
    game.stategrid[idx] = getcellstate(game.alivegrid,idx)
  end
  game.alivegrid .= updatedcell.(game.stategrid, Ref(game.rules))
end

function printboard(game::gamestate)
  for row in eachrow(game.alivegrid)
    for item in row
      printstyled("██", color = item ? :green : :blue)
    end
    println()
  end
  println()
end

function runrounds!(game::gamestate, nrounds::Int64, p::Bool=false, delay::Real=0.1, pbar::Bool=false)
  for i in (pbar ? ProgressBar(1:nrounds) : 1:nrounds)
    if p
      printboard(game)
      sleep(delay)
    end
    runiteration!(game)
  end
  if p
    printboard(game)
    sleep(delay)
  end
end

function savegrid(grid::Matrix{Bool},fname::String)
  save(fname, grid)
end

function numtorule(n)
  digits(n, base=2, pad = 18)
end

function ruletocoords(n)
  return (n & 0x1ff, n >> 9)
end

function coords2region(c::Tuple)
  return (n*c[1]+1:n*c[1]+n,n*c[2]+1:n*c[2]+n)
end

const n=64
eachrule = 0:2^18-1

begin
  function gliderinrulen(nrule::Int)
    game = gamestate(fill(false, n, n), fill(0x00, n, n), 0, numtorule(UInt32(nrule)))
    game.alivegrid[Int64(n/2-1):Int64(n/2+1),Int64(n/2-1):Int64(n/2+1)] = Bool[
      0,1,0,
      0,0,1,
      1,1,1,
    ]
    runrounds!(game, 24)
    return game.alivegrid
  end
  allthestuff = fill(false,512n,512n)
  @time Threads.@threads :greedy for r in ProgressBar(eachrule)
    allthestuff[coords2region(ruletocoords(r))...] .= gliderinrulen(r);
  end
  println()
  @time save("final.png", allthestuff)
end

# rnum = rand(eachrule)
# println(rnum)
# game = gamestate(fill(false, n, n), fill(0x00, n, n), 0, numtorule(rnum))
# game.alivegrid[Int64(n/2-1):Int64(n/2+1),Int64(n/2-1):Int64(n/2+1)] = Bool[
#   0,1,0,
#   0,0,1,
#   1,1,1,
# ]
# runrounds!(game, 1024, false, 0, true)
# savegrid(game.alivegrid, "$rnum.png")
