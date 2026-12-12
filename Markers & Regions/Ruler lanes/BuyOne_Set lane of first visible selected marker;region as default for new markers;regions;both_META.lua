--[[
ReaScript name: BuyOne_Set lane of first visible selected marker;region as default for new markers;regions;both_META.lua (5 scripts)
Author: BuyOne
Website: https://forum.cockos.com/member.php?u=134058 or https://github.com/Buy-One/REAPER-scripts/issues
Version: 1.0
Changelog: #Initial release
Licence: WTFPL
REAPER: at least v5.962
Extensions:
Metapackage: true
Provides: 	[main=main,midi_editor] .
				. > BuyOne_Set lane of first visible selected marker as default for new markers.lua
				. > BuyOne_Set lane of first visible selected region as default for new regions.lua
				. > BuyOne_Set lane of first visible selected marker or region as default for new markers and regions.lua
				. > BuyOne_Set lane of first visible selected marker as default for new markers exclusively.lua
				. > BuyOne_Set lane of first visible selected region as default for new regions exclusively.lua
About:	If this script file name is suffixed with META, 
			when executed it will automatically spawn 
			all individual scripts included in the package 
			into the directory of the META script and will 
			import them into the Action list from that directory.

			If there's no META suffix in this script file name 
			it will perfom the operation indicated in its name.

			If the lane of the selected marker/region is already
			default for both, scripts which set default exclusively
			make a visible lane immediately preceding the target 
			lane, the default for other type of objects. If the 
			target lane is the tompost the default for other type 
			of objects is moved to a visible lane immediately 
			following the target lane. If the target lane is the
			only one visible, the same logic is applied to moving
			the default for other type of objects to hidden lanes
			when confirmed by the user. If the target lane is the
			only one visible and is the bottommost, the default 
			for other type of objects is moved to a hidden lane 
			immediately preceding the target lane when confirmed 
			by the user
]]


local Debug = ""
function Msg(...)
-- accepts either a single arg, or multiple pairs of value and caption
-- caption must follow value because if value is nil
-- and the vararg ends with it, it will be ignored
-- because nil isn't a valid table value, and won't be displayed
-- so vararg must not be allowed to end with nil when multiple
-- arguments are passed, i.e. always end with a caption
	if #Debug:gsub(' ','') > 0 then -- OR Debug:match('%S') // declared outside of the function, allows to only didplay output when true without the need to comment the function out when not needed, borrowed from spk77
	local t = {...} -- constucting table this way, i.e. by packing, allows getting table length even if it contains nils
	--	local str = #t == 1 and tostring(t[1])..'\n' or not t[1] and 'nil\n' or ''
	local str = #t < 2 and tostring(t[1])..'\n' or '' -- covers cases when table only contains a single nil entry in which case its length is 0 or a single valid entry in which case its length is 1
		if #t > 1 then -- OR if #str == 0
			for i=1,#t,2 do
				if i > #t then break end
			local val, cap = t[i], t[i+1]
			str = str..tostring(cap)..' = '..tostring(val)..'\n'
			end
		end
	reaper.ShowConsoleMsg(str)
	end
end


local r = reaper


function no_undo()
-- do return end
end


function space(num)
return tonumber(num) and (' '):rep(num) or ''
end



function META_Spawn_Scripts(fullpath, fullpath_init, scr_name, names_t)

	local function Dir_Exists(path) -- ONLY NEEDED IF SCRIPTS INSTALLATION PATH IS PROVIDED BY THE USER, which is disabled in this function and META script path is used automatically
	local path = path:match('^%s*(.-)%s*$') -- remove leading/trailing spaces // OR ('(%S.+)%s*$')
	local sep = path:match('[\\/]')
		if not sep then
			-- if path is disk root where the separator isn't listed, use forward slash, which should work on Windows as well
			if path:match('^%u:$') then sep = '/'
			else return -- likely not a string representing a path
			end
		end
	path = path:match('.+[\\/]$') and path:sub(1,-2) or path -- last separator is removed so the path is properly formatted for os.rename()
	local OS = r.GetAppVersion()
	local win = not OS:match('/') or OS:match('/x')
		if win then
		local _, mess = io.open(path)
		return #path:gsub('[%c%.]', '') > 0 and mess and mess:match('Permission denied') and path..sep -- dir exists // this one is enough HOWEVER THIS IS ALSO THE RESULT IF THE path var ONLY INCLUDES DOTS, therefore gsub ensures that besides dots there're other characters
		else
		-- on Windows this doesn't work for directories in REAPER but works with external Lua runtimes, in ZeroBrane for example
		local ok, mess, code = os.rename(path, path)
		return (ok or code == 13) and path..sep -- 13 is error code for 'exists but permission denied' on some systems
		end
	end


	local function Esc(str)
		if not str then return end -- prevents error
	-- isolating the 1st return value so that if vars are initialized in a row outside of the function the next var isn't assigned the 2nd return value
	local str = str:gsub('[%(%)%+%-%[%]%.%^%$%*%?%%]','%%%0')
	return str
	end

	local function script_is_installed(fullpath)
	local sep = r.GetResourcePath():match('[\\/]')
		for line in io.lines(r.GetResourcePath()..sep..'reaper-kb.ini') do
		local path = line and line:match('.-%.lua["%s]*(.-)"?')
			if path and #path > 0 and fullpath:match(Esc(path)) then -- installed
			return true end
		end
	end

		if not fullpath:match(Esc(scr_name)) then return true end -- will prevent running the function in individual scripts, but allow their execution to continue if the META script isn't functional (doesn't include a menu), if it is - other means of management are employed in the main routine

local names_t, content = names_t

	if not names_t or #names_t == 0 then -- if names table isn't supplied search names list in the header
	-- load this script
	local this_script = io.open(fullpath, 'r')
	content = this_script:read('*a')
	this_script:close()
	names_t, found = {}
		for line in content:gmatch('[^\n\r]+') do
			if line and line:match('Provides:') then found = 1 end
			if found and line:match('%.lua') then
			names_t[#names_t+1] = line:match('.+[/](.+[%w])') or line:match('BuyOne.+[%w]') -- in case the new script name line includes a subfolder path, the subfolder won't be created, trimming trailing spaces if any because they invalidate file path
			elseif found and #names_t > 0 then
			break -- the list has ended
			end
		end
	end

	if names_t and #names_t > 0 then

		-- load this script if wasn't loaded above to parse the header for file names list
		if not content then
		local this_script = io.open(fullpath, 'r')
		content = this_script:read('*a')
		this_script:close()
		end

	local path = fullpath:match('(.+[\\/])') -- WHEN NOT GETTING PATH FROM USER INPUT, USE META SCRIPT PATH

		------------------------------------------------------------------------------------
		-- spawn scripts
		-- NO USER SETTINGS
		for k, scr_name in ipairs(names_t) do
		local new_script = io.open(path..scr_name, 'w') -- create new file
	--	content = content:gsub('ReaScript name:.-\n', 'ReaScript name: '..scr_name..'\n', 1) -- replace script name in the About tag // commented out to keep META script original name in the header so user can find it later and re-generate individual scripts if needed
		new_script:write(content)
		new_script:close()
		end

		--------------------------------------------------------------------------------------

		-- CONDITION BY THE SCRIPT BEING INSTALLED TO OTHERWISE ALLOW SPAWNING SCRIPTS WITH INSTALLER SCRIPT VIA dofile() WITHOUT INSTALLATION ONLY FOR THE SAKE OF SETTINGS TRANSFER WHICH IS SUPPOSED TO BE DONE WHILE THE SCRIPT IS IN A TEMP FOLDER, get_action_context() alone is useless as a condition since when this script is executed via dofile() from the installer script the function returns props of the latter
	--	if script_is_installed(fullpath) then -- install individual scripts
	-- OR, which is more efficient, in the scenario described above this condition will be false
		if fullpath_init:match('.+[\\/](.+)') == scr_name then -- install individual scripts
			for _, sectID in ipairs{0,32060} do -- Main, MIDI Ed // per script list
				for k, scr_name in ipairs(names_t) do
				local result = r.AddRemoveReaScript(true, sectID, path..scr_name, true) -- add, commit true // doesn't affect the props of an already installed script if attempts to install it again, so is safe
				end
			end
		end

	end

end


function Invalid_Script_Name(scr_name,...)
-- check if necessary elements, case agnostic, are found in script name and return the one found;
-- if elements are patterns or contain patterns Esc() function
-- in scr_name:lower():match(Esc(elm:lower())) should not be used

	if scr_name then
	local t = {...}

		for k, elm in ipairs(t) do
			if scr_name:lower():match(elm:lower()) then return elm end -- at least one match was found
		end
	end

	local function Rep(n) -- number of repeats, integer
	return (' '):rep(n)
	end

-- either no keyword was found in the script name or no keyword arguments were supplied
local br = '\n\n'
r.MB([[The script name has been changed]]..br..Rep(7)..[[which renders it inoperable.]]..br..
[[   please restore the original name]]..br..[[  referring to the name in the header,]]..br..
Rep(20)..[[or reinstall it.]], 'ERROR', 0)

end
-- USE:
--[[
local keyword = Invalid_Script_Name3(scr_name, 'right', 'left', 'up', 'down')
	if not keyword then r.defer(no_undo) end

	if keyword == 'right' then
	-- DO STUFF
	elseif keyword == 'left' then
	-- DO STUFF
	-- ETC.
	end

-- OR
	if not Invalid_Script_Name(scr_name, 'right', 'left', 'up', 'down') then
	return r.defer(no_undo) end

	if scr_name:match('right') then
	-- DO STUFF
	elseif scr_name:match('left') then
	-- DO STUFF
	-- ETC.
	end

-- OR, if not all keywords are expected to occur in the same script name
-- run the function several times inline with OR operator, i.e.

	if not Invalid_Script_Name(scr_name, 'marker', 'right', 'left')
	or not Invalid_Script_Name(scr_name, 'region', 'right', 'left')
	then etc...

]]


function Parse_Script_Name(scr_name, t)
-- case agnostic
local t_len = #t -- store here since with nils length will be harder to get
	for k, elm in ipairs(t) do
	t[k] = scr_name:lower():match(elm:lower()) --or false -- to avoid nils in the table, although still works with the method below
	end
-- return table.unpack(t) -- without nils
return table.unpack(t,1,t_len) -- not sure why this works, not documented anywhere, but does return all values if some of them are nil even without the n value (table length) in the 1st field
-- found mentioned at
-- https://stackoverflow.com/a/1677358/8883033
-- https://stackoverflow.com/questions/1672985/lua-unpack-bug
-- https://uopilot.tati.pro/index.php?title=Unpack_(Lua)
end



function Error_Tooltip(text, caps, spaced, x2, y2, want_color, want_blink)
-- the tooltip sticks under the mouse within Arrange
-- but quickly disappears over the TCP, to make it stick
-- just a tad longer there it must be directly under the mouse
-- not directly under the mouse the tooltip sticks if mouse is over Arrange
-- but soon disappears if mouse is in the TCP area but not over the TCP
-- and immediately disappears if the mouse is over the TCP
-- caps and spaced are booleans, caps doesn't apply to non-ANSI characters
-- x2, y2 are integers to adjust tooltip position by
-- want_color is boolean to enable temporary ruler coloring to emphasize the error
-- want_blink is boolean to enable ruler color blinking
local x, y = r.GetMousePosition()
--[[ IF USING WITH gfx
local x, y = 0,0 -- set to 0 so that they can be overridden with x2 and y2 arguments which are passed as gfx.clienttoscreen(0,0) so that the tooltip is displayed over the gfx window
]]
local text = caps and text:upper() or text
local utf8 = '[\0-\127\194-\244][\128-\191]*'
local text = spaced and text:gsub(utf8,'%0 ') or text -- supporting UTF-8 char
local x2, y2 = x2 and math.floor(x2) or 0, y2 and math.floor(y2) or 0
r.TrackCtl_SetToolTip(text, x+x2, y+y2, true) -- topmost true
-- r.TrackCtl_SetToolTip(text:upper(), x, y, true) -- topmost true
-- r.TrackCtl_SetToolTip(text:upper():gsub('.','%0 '), x, y, true) -- spaced out // topmost true
	if want_color then
	local color_init = r.GetThemeColor('col_tl_bg', 0)
	local color = color_init ~= 255 and 255 or 65535 -- use red or yellow of red is taken
		if want_blink then
		    for i = 1, 100 do
				if i == 1 or i == 40 or i == 80 then
				r.SetThemeColor('col_tl_bg', color, 0)
				elseif i == 20 or i == 60 or i == 100 then
				r.SetThemeColor('col_tl_bg', color_init, 0)
				end
			r.UpdateTimeline()
			end
		else
		r.SetThemeColor('col_tl_bg', color, 0) -- Timeline background
			for i = 1, 200 do -- ensures that the warning color sticks for some time
			-- without the function inside the loop the end (200) value must be much greater
			r.UpdateTimeline()
			end
		r.SetThemeColor('col_tl_bg', color_init, 0) -- Timeline background // restore the orig color
		r.UpdateTimeline() -- without this function the color will only be restored when user clicks within the Arrange
		end
	end
--[[
-- a time loop can be added to run until certain condition obtains, e.g.
local time_init = r.time_precise()
repeat
until condition and r.time_precise()-time_init >= 0.7 or not condition
]]
r.UpdateTimeline() -- might be needed because tooltip can sometimes affect graphics
end



function REAPER_Ver_Check(build, want_later, want_earlier, want_current)
-- build is REAPER build number as string, the function must be followed by 'do return end'
-- want_later, want_earlier and want_current are booleans
-- obviously want_later and want_earlier are mutually exclusive
-- want_later includes current, want_earlier is the up-to version
local ref_build = build and tonumber(build) -- not reusing build var because tonumber() truncates 0 in x.x0
cur_buld = tonumber(r.GetAppVersion():match('[%d%.]+'))
local later, earlier, current = cur_buld >= ref_build, cur_buld < ref_build, cur_buld == ref_build
local err = 'the script requires \n\n '
local err = want_later and not later and '   '..err..' reaper '..build..' and later '
or want_earlier and not earlier and '\t'..err..'reaper not later than '..build
or want_current and not current and ' '..err..'  reaper build '..build
	if err then
	local x,y = r.GetMousePosition()
	err = err:upper():gsub('.','%0 ')
	r.TrackCtl_SetToolTip('\n\n '..err..' \n\n ', x, y+10, true) -- topmost true
	return true
	end -- 'ReaScript:Run' caption is displayed in the menu bar but no actual undo point is created because Undo_BeginBlock() isn't yet initialized, here and elsewhere
end


function Get_Ruler_Lane_Count(want_visible)
-- since before build 7.71 lane count isn't accessible via API
-- the function uses a hack of creating a temp marker
-- and force moving it to another lane starting from lane
-- at index 100
-- if lane at the destination index doesn't exist the marker
-- is not moved and its original lane index remains the same,
-- but it's moved as soon as a valid lane index is found
-- and since the movement is attempted in reverse,
-- the first lane index associated with successful movement
-- will be the index of the last available lane;
-- alternative function https://forum.cockos.com/showpost.php?p=2928073

	-- only supported since build 7.62
	if not r.GetRegionOrMarker then return end

local lane_count = 0

	if tonumber(r.GetAppVersion():match('[%d%.]+')) >= 7.71 then
	lane_count = r.GetSetProjectInfo(0, 'RULER_LANE_COUNT', 0, false) -- is_set false
	else
	r.PreventUIRefresh(1)
	local index = r.AddProjectMarker(0, false, 0, 0, '', 0xFFFF) -- isrgn false, pos 0, rgnend 0, wantidx 0xFFFF, to be able to easily find it for deletion // insert temp marker
	local obj = r.GetRegionOrMarker(0, 0, '') -- index 0, guidStr empty // the function requires timeline index BUT INSERTING THE TEMP MARKER AT POS 0 MAY NOT NECESSARILY MAKE IT THE VERY FIRST IN THE PROJECT IF THERE'S ANOTHER OBJECT ON THE LANE ABOVE, SO A SAFER WAY IS LOOKING FOR IT IN THE LOOP BELOW
--[[
	local i, obj = 0
		repeat
		local retval, isrgn, pos, rgnend, name, vis_idx = r.EnumProjectMarkers(i)
			if retval > 0 and vis_idx == 0xFFFF then
			obj = r.GetRegionOrMarker(0, i, '') -- requires timeline index, not the displayed one
			break end
		i=i+1
		until retval == 0
--]]
	r.SetRegionOrMarkerInfo_Value(0, obj, 'B_HIDDEN', 1) -- hide, although not strictly necessary thanks to PreventUIRefresh()
	local parm = 'I_LANENUMBER'
	local lane_idx_init = r.GetRegionOrMarkerInfo_Value(0, obj, parm)
	local lane_count
		for i=100,0,-1 do -- the max lane count was increased to 48 in build 7.78, so 100 it's a bit much
		r.SetRegionOrMarkerInfo_Value(0, obj, parm, i)
		local lane_idx = r.GetRegionOrMarkerInfo_Value(0, obj, parm)
			if lane_idx ~= lane_idx_init then
			-- if the very last lane is default for markers, the temp marker will be inserted there
			-- and during the loop will only be able to move to a lane at a lower index,
			-- in which case fall back on the original lane index as the heighest
			lane_count = lane_idx < lane_idx_init and lane_idx_init or lane_idx
			break
			end
		end
	r.DeleteProjectMarker(0, index, false) -- isrgn false // delete temp marker
	--r.UpdateTimeline() -- required for proper UI update after change, but unnecessary due to PreventUIRefresh()
	r.PreventUIRefresh(-1)

	-- if there's one lane only the temp marker won't be able to move anywhere
	-- hence fall back on its original lane index
	lane_count = (lane_count or lane_idx_init)+1 -- +1 because lane index returned by GetRegionOrMarkerInfo_Value is 0-based
	end

local t = {}
t.count = lane_count -- if storing indices in a non-sequencial array, i.e. t[i] = '', store lane count here to prevent false positive in available lanes evaluation with next(t) when there're no lanes as would be the case if it were stored after lane storage
	for i=0, lane_count-1 do
		if want_visible and r.GetSetProjectInfo(0, 'RULER_LANE_HIDDEN:'..i, 0, false) == 0 -- is_set false
		or not want_visible
		then
		t[#t+1] = i
		end
	end

return t

end



	if REAPER_Ver_Check('7.62', 1) -- want_later true, includes current
	then return r.defer(no_undo) end


local is_new_value, fullpath_init, sect_ID, cmd_ID, mode, resol, val, contextstr = r.get_action_context()
local fullpath = debug.getinfo(1,'S').source:match('^@?(.+)') -- if the script is run via dofile(), loadfile() or require() from installer script or a host script the above function will return installer/host script path which is irrelevant for this script
local scr_name = fullpath_init:match('.+[\\/].-_(.+)%.%w+') -- without path, scripter name and file ext // for cases where META script itself does display menu when executed // fullpath_init insures that if the script functionality depends on its name the script doesn't run when executed via dofile() or loadfile() from the installer script because get_action_context() returns path to the installer script as fullpath_init, in fact fits both cases, i.e. META script with and without menu

--[[--------- UNCOMMMENT IN CLEAN VERSION
	-- doesn't run in non-META scripts
	-- !!! IF THE META SCRIPT IS ITSELF FUNCTIONAL (INCLUDES MENU) THE 'if ... then ... end' STATEMENT IS UNNECESSARY
	if not META_Spawn_Scripts(fullpath, fullpath_init, 'my_Set lane of visible selected marker;region as default for new markers;regions;both_META.lua', names_t) -- CHANGE SCR NAME IN THE CLEAN VERSION to 'BuyOne_Set lane of visible selected marker;region as default for new markers;regions;both_META.lua', names_t is optional only if constructed outside of the function, otherwise names are collected from the list in the header
	then return r.defer(no_undo) end -- abort if META script but continue if not
--]]

	-- to be used in functional META scripts (with menu)
	-- FOR HOW TO USE META SCRIPT AS A MENU SCRIPT SEE
	-- (Un)Collapse envelope lanes v2_META.lua
	if scr_name:lower():match('^script updater and installer') -- whether this script is run via installer script in which case get_action_context() returns the installer script path, exit so the META script doesn't run during installation
	then return r.defer(no_undo) end

--[-[--------------- NAME TESTING
local t = {
'lane selected marker for new markers',
'lane selected region for new regions',
'lane selected marker or region for new markers and regions',
'lane selected marker for new markers exclusively',
'lane selected region for new regions exclusively',
}
scr_name = t[5]
--]]


	if not Invalid_Script_Name(scr_name, 'selected')
	or not Invalid_Script_Name(scr_name, 'lane')
	or not Invalid_Script_Name(scr_name, 'marker', 'region', 'markers', 'regions')
	then return r.defer(no_undo) end


local lanes_t = Get_Ruler_Lane_Count(1) -- want_visible true

	if lanes_t.count == 1 and #lanes_t > 0 then -- the only lane is visible // if it's hidden no selected object will be found below
	Error_Tooltip('\n\n the lane is already default \n\n', 1, 1) -- caps, spaced true
	return r.defer(no_undo)
	end

local both, marker, excl = Parse_Script_Name(scr_name, {'marker or region', 'marker', 'exclusively'})
local Get, GetSet, lane_idx, default = r.GetRegionOrMarkerInfo_Value, r.GetSetProjectInfo
local i = 0
	repeat
	local retval, isrgn, pos, rgnend, name, num = r.EnumProjectMarkers(i)
		if retval > 0 and (both or marker and not isrgn or not marker and isrgn) then
		local obj = r.GetRegionOrMarker(0, i, '') -- guidStr empty string, getting by index
			if Get(0, obj, 'B_VISIBLE') == 1 and Get(0, obj, 'B_UISEL') == 1 then -- both object and lane are visible
			lane_idx = Get(0, obj, 'I_LANENUMBER')
			default = GetSet(0, 'RULER_LANE_DEFAULT:'..lane_idx, 0, false) -- is_set false
			break
			end
		end
	i=i+1
	until retval == 0


local err = not lane_idx and 'no selected '..(both or marker or 'region') -- OR 'no default'
or default > 0 and ( both and default == 3 or marker and (excl and default == 2 or not excl and default ~= 1)
or not marker and (excl and default == 1 or not excl and default ~= 2) )
and 'the lane is already default'

	if err then
	Error_Tooltip('\n\n '..err..' \n\n', 1, 1) -- caps, spaced true
	return r.defer(no_undo)
	end

local val = both and 3 or marker and 2 or 1

	if not excl then -- if exclusive is true the block will be initialized after search for available lane to move the alternative default to below
	r.Undo_BeginBlock()
	else
	-- since it's impossible to set default exclusively if lane is already default for both
	-- because value 3 overrides 1 or 2,
	-- move alternative default to a lane immediately preceding the target lane
	-- unless the target lane is the topmost in which case alternative default is moved
	-- to lane immediately below the target lane

	-- first look for available lane among the visible ones
	local idx
		for k, v in ipairs(lanes_t) do
			if v == lane_idx then idx = k break end
		end
	idx = lanes_t[idx-1] or lanes_t[idx+1]
	local prompt = space(10)..'No visible lanes to move\n\n'..space(12)
	..'alternative default to.\n\n   Wish to move it to a hidden lane?'
	idx = idx
	-- if visible lane wasn't found to move alternative default to, use hidden lanes
	or r.MB(prompt, 'PROMPT', 1) == 1
	and (lane_idx > 0 and lane_idx-1 or lane_idx == 0 and 1 or 0)
		if not idx then return r.defer(no_undo) end -- user aborted
	local val = val == 1 and 2 or 1
	r.Undo_BeginBlock()
	GetSet(0, 'RULER_LANE_DEFAULT:'..idx, val, true) -- is_set true
	end

GetSet(0, 'RULER_LANE_DEFAULT:'..lane_idx, val, true) -- is_set true

r.Undo_EndBlock(scr_name, -1)





