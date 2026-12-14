--[[
ReaScript name: BuyOne_Toggle bypass of all parameter modulation in focused FX.lua
Author: BuyOne
Website: https://forum.cockos.com/member.php?u=134058 or https://github.com/Buy-One/REAPER-scripts/issues
Version: 1.0
Changelog: #Initial release
Licence: WTFPL
REAPER: at least v5.962
Extensions: SWS/S&M recommeded, not mandatory
Provides: [main=main,midi_editor] .
About: 	Toggle direction is determined by the presence
		of at least one unbypassed parameter modulation
		link. If found, parameter modulation is bypassed
		otherwise - unbypassed. When bypassing, the script
		respects parameter modulation links already bypassed 
		(whose existence is only possible with manual
		bypassing, because the script bypasses all links
		at once) so that when unbypassing, these remain bypassed.

]]


-----------------------------------------------------------------------------
------------------------------ USER SETTINGS --------------------------------
-----------------------------------------------------------------------------

-- As of REAPER build 7.86 when parameter modulation
-- link is bypassed, touching control of FX slave parameter
-- clears the link entirely, which means that while the link
-- is bypassed it's impossible to change the FX slave parameter
-- AND keep parameter modulation intact,
-- bug report: https://forum.cockos.com/showthread.php?t=313470,
-- however this doesn't happen when FX parameter envelope
-- is enabled, or was enabled at least once and deleted,
-- and in the latter case the issue returns when the project
-- is reloaded, so in order to prevent this issue across all
-- project sessions modulated parameter has to have an enabled
-- envelope.
-- This however won't work for input / Moniroting FX because
-- they cannot have envelopes.
-- This however won't work for input / Moniroting FX because
-- they cannot have envelopes.

-- If this setting is enabled, when bypassing parameter modulation
-- the script will create an envelope for each modulated
-- parameter that doesn't already have one, just to safeguard
-- from loss of parameter modulation link while bypassed,
-- such envelope is automatically set to be hidden and bypassed
-- so it won't affect the behavior of the modulated FX control;
-- if the setting is disabled, the script still creates an envelope
-- if one doesn't exist yet, but immediately deletes it,
-- this workaround only works for the duration of the current
-- session, as explained above;
-- to enable the setting insert any alphanumeric
-- character between the quotes
KEEP_GUARD_ENVELOPES = ""

-----------------------------------------------------------------------------
-------------------------- END OF USER SETTINGS -----------------------------
-----------------------------------------------------------------------------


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


function Esc(str)
	if not str then return end -- prevents error
-- isolating the 1st return value so that if multiple var assignnments are performed outside of the function the next var isn't assigned the 2nd return value
local str = str:gsub('[%(%)%+%-%[%]%.%^%$%*%?%%]','%%%0')
return str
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



local function GetObjChunk(obj, want_proj)
-- obj is track, item, take or envelope;
-- want_proj is boolean to extract chunk from a temporary
-- project file rather than temporary track template if
-- certain data aren't stored in the latter, such as freeze chunks;
-- optionally relies on create_random_name() when extracting from temp files;
-- in order to use temp track template to extract the chunk
-- the target track must be selected;
-- https://forum.cockos.com/showthread.php?t=193686
-- https://raw.githubusercontent.com/EUGEN27771/ReaScripts_Test/master/Functions/FXChain
-- https://github.com/EUGEN27771/ReaScripts/blob/master/Various/FXRack/Modules/FXChain.lua
	if not obj then return end
local t = {}
-- 'TrackEnvelope*' works for take envelope as well
	for k, typename in ipairs({'MediaTrack*', 'MediaItem*', 'MediaItem_Take*', 'TrackEnvelope*'}) do
	t[#t+1] = r.ValidatePtr(obj, typename)
	end
local tr, item, take, env = table.unpack(t)
-- Try standard function -----
local obj = take and r.GetMediaItemTake_Item(obj) or obj
local t = tr and {r.GetTrackStateChunk(obj, '', false)} or (item or take) and {r.GetItemStateChunk(obj, '', false)} or env and {r.GetEnvelopeStateChunk(obj, '', false)} -- isundo = false // https://forum.cockos.com/showthread.php?t=181000#9
local ret, obj_chunk = table.unpack(t)
-- OR
-- local ret, obj_chunk = table.unpack(tr and {r.GetTrackStateChunk(obj, '', false)} or (item or take) and {r.GetItemStateChunk(obj, '', false)} or env and {r.GetEnvelopeStateChunk(obj, '', false)} or {x,x}) -- isundo = false // https://forum.cockos.com/showthread.php?t=181000#9
	if ret and obj_chunk and #obj_chunk >= 4194303 and not r.APIExists('SNM_CreateFastString') -- OR not r.SNM_CreateFastString
	then -- extract from temporary track template or project file in supported builds
		if tonumber(r.GetAppVersion():match('[%d%.]+')) < 6.53 or not tr then
		return 'err_mess'
		elseif tr then -- if no extension and the chunk is too large for the native function, extract chunk from a temporary track template or project file, mainly relevant for track chunk because it's potentially the largest, supported since 6.53
			if not want_proj and not r.IsTrackSelected(obj) then return 'err_mess' end
		local path = r.GetProjectPath() -- media path, if no project file returns default recording path
		path = path..path:match('[\\/]')..(create_random_name and create_random_name(4) or 'TMP_LATE') -- without file extension, unnecessary and lengthens file name risking to hit path character limit if too deep // since file extension is ommitted the likelihood of collision with existing file drops significantly so create_random_name() function could be dispensed with
		r.Main_SaveProjectEx(0, path, want_proj and 0 or 1|2|4) -- save as temp project or SELECTED tracks template with items and envelopes
		local f = io.open(path, 'r')
			if f then
			obj_chunk = f:read('*a'); f:close(); os.remove(path) -- if temp proj file or SELECTED tracks template was created, this will return its entire content
				if not want_proj then return true, obj_chunk
				else -- extract track chunk from temp proj file
				-- in project file '<TRACK' header is followed by the track GUID in the same line, but not in track template,
				-- still this doesn't break the track when such chunk is set
				local ret, GUID = r.GetSetMediaTrackInfo_String(obj, 'GUID', '', false) -- is_set false
				local chunk, found = ''
					for line in obj_chunk:gmatch('[^\n\r]+') do
					line = line:match('%S.*') -- flatten the identation in the project file data and accounting for a single character on the line such as <>, and empty line, which is likely to conclude the project file
						if line and line:match('<TRACK') then -- not validating track GUID on this line because this format only applies to project file
							if found then break -- track chunk which follows the target one
							else
							chunk = chunk..(#chunk > 0 and '\n' or '')..line -- start assembling chunk and keep until track GUID is validated
							end
						elseif #chunk > 0 then
						chunk = chunk..'\n'..line -- assemble the chunk
							if line:match('TRACKID') then
								if line:match('{.-}') == GUID then -- target track
								found = 1 -- target track found, the chunk will keep being assembled
								else
								chunk, found = '' -- reset
								end
							end
						end
					end
				return true, chunk
				end
			end
		end
	elseif ret and obj_chunk and #obj_chunk < 4194303 then return ret, obj_chunk -- 4194303 bytes (4.194303 Mb) = (4096 kb * 1024 bytes) - 1 byte // since build 4.20 http://reaper.fm/download-old.php?ver=4x
	end
-- If chunk_size >= max_size, use wdl fast string --
local fast_str = r.SNM_CreateFastString('')
	if r.SNM_GetSetObjectState(obj, fast_str, false, false) -- setnewvalue and wantminimalstate = false
	then obj_chunk = r.SNM_GetFastString(fast_str)
	end
r.SNM_DeleteFastString(fast_str)
	if obj_chunk then return true, obj_chunk end
end



function Err_mess() -- if chunk size limit is exceeded and SWS extension isn't installed
local sws_ext_err_mess = "            The size of the data requires\n\n  the SWS/S&M extension to handle them.\n\nIf it's installed then it needs to be updated.\n\n         After clicking \"OK\" a link to the\n\n SWS extension website will be provided\n\n\tThe script will now quit."
local sws_ext_link = 'Get the SWS/S&M extension at\n\nhttps://www.sws-extension.org/\n\nOR\n\nhttps://github.com/reaper-oss/sws/tags'
local resp = r.MB(sws_ext_err_mess,'ERROR',0)
	if resp == 1 then r.Main_OnCommand(42663, 0) end -- ReaScript: Show ReaScript console // to override preference at Plug-ins -> ReaScript -> Do not auto-open ReaScript console which was added in 7.28, while the action was added in 7.0
r.ShowConsoleMsg(sws_ext_link, r.ClearConsole())
end



local function SetObjChunk(obj, obj_chunk)
-- obj is track, item, take or envelope;
	if not (obj and obj_chunk) then return end
local t = {}
-- 'TrackEnvelope*' works for take envelope as well
	for k, typename in ipairs({'MediaTrack*', 'MediaItem*', 'MediaItem_Take*', 'TrackEnvelope*'}) do
	t[#t+1] = r.ValidatePtr(obj, typename)
	end
local tr, item, take, env = table.unpack(t)
local obj = take and r.GetMediaItemTake_Item(obj) or obj
return tr and r.SetTrackStateChunk(obj, obj_chunk, false) or (item or take) and r.SetItemStateChunk(obj, obj_chunk, false) or env and r.SetEnvelopeStateChunk(obj, obj_chunk, false) -- isundo is false // https://forum.cockos.com/showthread.php?t=181000#9
end



function GetFocusedFX() -- complemented with GetMonFXProps() to get Mon FX in builds prior to 6.20
-- DUE TO REASCRIPT API BEHAVIOR DOESN'T RETURN TRUTH IMMEDIATELY AFTER IMPORT
-- OF A TRACK TEMPLATE OF AN FX CHAIN PRESET SAVED WITH OPEN FX WINDOWS;
-- IN THIS SCENARIO, IF UI OF THE FX SELECTED IN THE OPEN FX CHAIN
-- IS DISPLAYED IN A FLOATING WINDOW, CLICKING THE FX CHAIN WINDOW
-- DOESN'T MAKE THE FX LAST FOCUSED AND THE FUNCTION STILL RETURNS FALSE

	if not r.GetTouchedOrFocusedFX then -- older than 7.0

	local retval, tr_num, itm_num, fx_num = r.GetFocusedFX()
	-- Returns 1 if a track FX window has focus or was the last focused and still open, 2 if an item FX window has focus or was the last focused and still open, 0 if no FX window has focus. tracknumber==0 means the master track, 1 means track 1, etc. itemnumber and fxnumber are zero-based. If item FX, fxnumber will have the high word be the take index, the low word the FX index.
	-- if take fx, item number is index of the item within the track (not within the project) while track number is the track this item belongs to, if not take fx itm_num is -1, if retval is 0 the rest return values are 0 as well
	-- if src_take_num is 0 then track or no object ???????

	local mon_fx_num = GetMonFXProps() -- expected >= 0 or > -1

	local tr = retval > 0 and (r.GetTrack(0,tr_num-1) or r.GetMasterTrack()) or retval == 0 and mon_fx_num >= 0 and r.GetMasterTrack() -- prior to build 6.20 Master track has to be gotten even when retval is 0

	local item = retval == 2 and r.GetTrackMediaItem(tr, itm_num)
	-- high word is 16 bits on the left, low word is 16 bits on the right
	local take_num, take_fx_num = fx_num>>16, fx_num&0xFFFF -- high word is right shifted by 16 bits (out of 32), low word is masked by 0xFFFF = binary 1111111111111111 (16 bit mask); in base 10 system take fx numbers starting from take 2 are >= 65536
	local take = retval == 2 and r.GetMediaItemTake(item, take_num)
	local fx_num = retval == 2 and take_fx_num or retval == 1 and fx_num or mon_fx_num >= 0 and 0x1000000+mon_fx_num -- take or track fx index (incl. input/mon fx) // unlike in GetLastTouchedFX() input/Mon fx index is returned directly and need not be calculated // prior to build 6.20 Mon FX have to be gotten when retval is 0 as well // 0x1000000+mon_fx_num is equivalent to 16777216+mon_fx_num
	--	local mon_fx = retval == 0 and mon_fx_num >= 0
	--	local fx_num = mon_fx and mon_fx_num + 0x1000000 or fx_num -- mon fx index

	local obj = take or tr -- take is first to prevent false positive because when take is valid track is valid as well

		if obj then
		local GetFXName, GetFXGUID, GetIOSize, GetNamedConfigParm, GetEnabled, GetOffline = table.unpack(take and {r.TakeFX_GetFXName, r.TakeFX_GetFXGUID, r.TakeFX_GetIOSize, r.TakeFX_GetNamedConfigParm, r.TakeFX_GetEnabled, r.TakeFX_GetOffline}
		or tr and {r.TrackFX_GetFXName, r.TrackFX_GetFXGUID, r.TrackFX_GetIOSize, r.TrackFX_GetNamedConfigParm, r.TrackFX_GetEnabled, r.TrackFX_GetOffline}) -- take is first to prevent false positive because when take valid track valud as well
		local fx_alias, fx_GUID = select(2, GetFXName(obj, fx_num)), GetFXGUID(obj, fx_num)
		local fx_name = fx_alias
		-- in builds older than 6.31 fx_name return value will be indentical to fx_alias
			if tonumber(r.GetAppVersion():match('[%d%.]+')) >= 6.31 then
			local ret
			ret, fx_name = GetNamedConfigParm(obj, fx_num, 'fx_name')
			-- comment out the following 2 lines if plugin architecture prefix is required in the returned name
			fx_name = fx_name:match('^JS:') and fx_name:match('JS: (.+) %[') -- excluding path
			or fx_name:match('^[VSTAUCLPDXi3]+:') and fx_name:match(': (.+)') or fx_name -- if Video processor
			end

		local bypassed = not GetEnabled(obj, fx_num)
		local offline = GetOffline(obj, fx_num)
		local input_fx = fx_num >= 0x1000000

		return retval, tr_num-1, tr, itm_num, item, take_num, take, fx_num, mon_fx_num >= 0, fx_alias, fx_name, fx_GUID, 	 bypassed, offline, input_fx -- tr_num = -1 means Master;
		end

	else -- supported since v7.0

	local retval, tr_num, itm_num, take_num, fx_num, parm_num = r.GetTouchedOrFocusedFX(1) -- 1 focused mode // parm_num only relevant for querying last touched (mode 0) or if the last focused window is still open, value 1 // supports Monitoring FX and FX inside containers, container itself can also be focused
	local tr = tr_num > -1 and r.GetTrack(0, tr_num) or retval and r.GetMasterTrack(0) -- Master track is valid when retval is true, tr_num in this case is -1
	local item = tr and r.GetTrackMediaItem(tr, itm_num)
	local take = item and r.GetTake(item, take_num)
	local obj = take or tr -- take is first to prevent false positive because when take is valid track is valid as well

		if obj then
		local GetFXName, GetFXGUID, GetIOSize, GetNamedConfigParm, GetEnabled, GetOffline = table.unpack(take and {r.TakeFX_GetFXName, r.TakeFX_GetFXGUID, r.TakeFX_GetIOSize, r.TakeFX_GetNamedConfigParm, r.TakeFX_GetEnabled, r.TakeFX_GetOffline}
		or tr and {r.TrackFX_GetFXName, r.TrackFX_GetFXGUID, r.TrackFX_GetIOSize, r.TrackFX_GetNamedConfigParm, r.TrackFX_GetEnabled, r.TrackFX_GetOffline}) -- take is first to prevent false positive because when take valid track valud as well
		local fx_alias, fx_GUID, is_cont = select(2, GetFXName(obj, fx_num)), GetFXGUID(obj, fx_num), GetIOSize(obj, fx_num) == 8
		local ret, fx_name = GetNamedConfigParm(obj, fx_num, 'fx_name')
		-- comment out the following 2 lines if plugin architecture prefix is required in the returned name
		fx_name = fx_name:match('^JS:') and fx_name:match('JS: (.+) %[') -- excluding path
		or fx_name:match('^[VSTAUCLPDXi3]+:') and fx_name:match(': (.+)') or fx_name -- if Video processor or Container

		local input_fx = fx_num >= 0x1000000 and fx_num <= 0x2000000 or fx_num-0x2000000 >= 0x1000000 -- or 16777216 instead of 0x1000000 and 33554432 instead of 0x2000000 // TrackFX_GetRecChainVisible() gives false positives because it's valid regardless of the window being focused
		local cont_fx = fx_num >= 33554432 -- or fx_num >= 0x2000000
		local mon_fx = retval and tr_num == -1 and input_fx
		local bypassed = not GetEnabled(obj, fx_num)
		local offline = GetOffline(obj, fx_num)

		return retval, tr_num, tr, itm_num, item, take_num, take, fx_num, mon_fx, fx_alias, fx_name, fx_GUID, bypassed, offline, input_fx, cont_fx, is_cont -- tr_num = -1 means Master
		end
	end

end



-- used in create_guard_envelopes() inside Toggle_Parameter_Modul_All_Parameters()
function Toggle_Env_State(arg, attr, state)
-- arg is either an envelope pointer or an array of envelope pointers
-- attr is table of integers:
-- 1 - visibility, 2 - bypass state, 3 - armed state, 4 - separate lane
-- state: nil - set the state signified by attr argument of all envelopes to off, true/false - toggle
-- if state is valid (true/false) its value stems from Get_Env_State()

local old_build = tonumber(r.GetAppVersion():match('[%d%.]+')) < 7.50 -- in older builds changes produced with the function GetSetEnvelopeInfo_String() aren't registered so undo point cannot be created, bug report https://forum.cockos.com/showthread.php?t=303814, and toggling must be done via a chunk, or with actions listed above that require selecting envelope which may not be the optimal solution
local t, env = type(arg) == 'table' and arg, r.ValidatePtr(arg, 'TrackEnvelope*') and arg
local state = state and 0 or 1 -- toggle
local st, fin = 1, env and 1 or t and #t
	for i=st, fin do
	local env = env or t[i]
		for k, attr in ipairs(attr) do
		local attr = attr == 1 and (old_build and 'VIS' or 'VISIBLE') or attr == 2 and (old_build and 'ACT' or 'ACTIVE')
		or attr == 3 and 'ARM' -- same in chunk and as a function attribute
		or attr == 4 and (old_build and 'VIS %d+' or 'SHOWLANE') -- in VIS attribute field 1 is visibility, field 2 is separate lane
			if old_build then
			local retval, env_chunk = r.GetEnvelopeStateChunk(env, '', false) -- isundo false
			-- when using chunk, arm state cannot be toggled
			-- in a bypassed envelope, because arm flag 1 isn't cleared
			-- on bypassing, so it first must be unbypassed,
			-- this is not a problem when using GetSetEnvelopeInfo_String() function
				if attr == 'ARM' and env_chunk:match('\nACT 0') then
				env_chunk = env_chunk:gsub('\nACT 0', '\nACT 1')
				end
			env_chunk = env_chunk:gsub('\n'..attr..' %d', '\n'..attr..' '..state)
			r.SetEnvelopeStateChunk(env, env_chunk, false) -- isundo false
			else
			r.GetSetEnvelopeInfo_String(env, attr, state, true) -- setNewValue true
			local take = r.Envelope_GetParentTake(env)
			-- redraw the graphics
				if take then
				r.UpdateItemInProject(r.GetMediaItemTake_Item(take))
				else
				r.TrackList_AdjustWindows(true) -- isMinor true, TCP only
				end
			end
		end
	end

end



-- used in create_guard_envelopes() inside Toggle_Parameter_Modul_All_Parameters()
function Delete_Env(env)
-- deletes with automation items
	if not env then return end
local take = r.Envelope_GetParentTake(env)
r.SetEnvelopeStateChunk(env, '.', false) -- isundo false
-- redraw the graphics
	if take then
	r.UpdateItemInProject(r.GetMediaItemTake_Item(take))
	else
	r.TrackList_AdjustWindows(true) -- isMinor true, TCP only // update tracklist if env was visible
	end
end



function Toggle_Parameter_Modul_All_Parameters(obj, fx_idx)
-- obj is track or take;
-- as of build 7.86 touching the control whose param modulation is bypassed
-- clears param modulation link entirely,
-- unless the control has or had an envelope even if it was deleted,
-- if an envelope was deleted the param modulation link is only protected
-- for the duration of project session, i.e. after project reload the bug returns,
-- same applies to a track template;
-- the workaround with envelopes doesn't work for input / Monitoring FX
-- because these cannot have envelopes;
-- if existing envelope is deleted from the ECP or with action 
-- 'Envelope: Clear or remove envelope', the bypassed param link is cleared as well,
-- HOWEVER this doesn't happen with the workaround, the bypassed link isn't cleared
-- when creating and immediately deleting a guard envelope before unbypassing it 
-- while KEEP_GUARD_ENVELOPES setting is false
-- bug report https://forum.cockos.com/showthread.php?t=313470

	local function create_guard_envelopes(obj, fx_idx, fx_chunk, parm_idx)
	r.PreventUIRefresh(1)
	local tr, take = r.ValidatePtr(obj, 'MediaTrack*'), r.ValidatePtr(obj, 'MediaItem_Take*')
	local Env = take and r.TakeFX_GetEnvelope or tr and r.GetFXEnvelope
		if fx_chunk then
			for parm_idx in fx_chunk:gmatch('<PROGRAMENV (%d+)') do
				if parm_idx and not Env(obj, fx_idx, parm_idx, false) then -- create false
				local env = Env(obj, fx_idx, parm_idx, true) -- create true
					if not KEEP_GUARD_ENVELOPES then
					-- delete envelope immediately after creation to ensure that param mod link
					-- isn't cleared when control whose param mod link is bypassed is touched,
					-- this will only protect bypassed param modulation link for the duration
					-- of the current project session
					Delete_Env(env)
				--[[ -- OR, but less disirable because changes envelope selection
					r.SetCursorContext(2, env)
					r.Main_OnCommand(40065, 0) -- Envelope: Clear or remove envelope
				--]]
					else Toggle_Env_State(env, {1, 2}, 1) -- set to hidden and bypassed
					end
				end
			end
		elseif not Env(obj, fx_idx, parm_idx, false) then -- create false
		local env = Env(obj, fx_idx, parm_idx, true) -- create true
			if not KEEP_GUARD_ENVELOPES then Delete_Env(env)
			else Toggle_Env_State(env, {1, 2}, 1) -- set to hidden and bypassed
			end
		end
	r.PreventUIRefresh(-1)
	end

local tr, take = r.ValidatePtr(obj, 'MediaTrack*'), r.ValidatePtr(obj, 'MediaItem_Take*')
local GetGUID, CountParams, GetParm, SetParm, GetSetExtState =
table.unpack(take and {r.TakeFX_GetFXGUID, r.TakeFX_GetNumParams, r.TakeFX_GetNamedConfigParm, r.TakeFX_SetNamedConfigParm, r.GetSetMediaItemTakeInfo_String}
or {r.TrackFX_GetFXGUID, r.TrackFX_GetNumParams, r.TrackFX_GetNamedConfigParm,
r.TrackFX_SetNamedConfigParm, r.GetSetMediaTrackInfo_String})
local GUID = GetGUID(obj, fx_idx)
local ret, excluded = GetSetExtState(obj, 'P_EXT:'..GUID..'_excluded_param', '', false) -- is set false
KEEP_GUARD_ENVELOPES = KEEP_GUARD_ENVELOPES:match('%S')
local toggle_off

	if tonumber(r.GetAppVersion():match('[%d%.]+')) < 6.71 then -- use chunk
	local ret, chunk = GetObjChunk(obj)
		if ret == 'err_mess' then return Err_mess() end
	local fx_chunk = chunk:match('(FXID '..Esc(GUID)..'.-)FXID') or chunk:match('(FXID '..Esc(GUID)..'.+)')
		if not fx_chunk:match('<PROGRAMENV') then return end -- no enabled parameter modulation
	toggle_off = fx_chunk:match('<PROGRAMENV %S+ 0') -- determine toggle direction, 0 is On
	local fx_chunk_toggled = ''
		for line in fx_chunk:gmatch('[^\n\r]+') do
			if line then
				if line:match('<PROGRAMENV') then
				local parm_idx = line:match('%d+') -- parameter index in the first numeral on the line
					if not toggle_off and not excluded:match('"'..parm_idx..'"') then -- toggle to On, because extended state is stored when toggling to Off
					line = line:gsub('<PROGRAMENV %S+', '%0 0') -- 0 is On
					GetSetExtState(obj, 'P_EXT:'..GUID..'_excluded_param', excluded, true) -- is set true // update
					elseif toggle_off then
						if line:match('<PROGRAMENV %S+ 1') then -- already Off, 1 is offMsg('exclude')
						excluded = excluded..'"'..parm_idx..'"' -- enclosing within quotes to securely remove, otherwise removing 1 may result in its removal from 10+, 21 etc.
						else
						line = line:gsub('<PROGRAMENV %S+', '%0 1') -- 1 is Off
						end
					end
				end
			fx_chunk_toggled = fx_chunk_toggled..(#fx_chunk_toggled > 0 and '\n' or '')..line
			end
		end
	fx_chunk = Esc(fx_chunk)
	fx_chunk_toggled = fx_chunk_toggled:gsub('%%','%%%%')
	chunk = chunk:gsub(fx_chunk, fx_chunk_toggled)
	r.Undo_BeginBlock()
	create_guard_envelopes(obj, fx_idx, fx_chunk) -- runs with each toggle pass even though once is enough, but there's no way to query whether envelope already existed for the parameter
	SetObjChunk(obj, chunk)
	else
	-- determine toggle direction
	local parm_mod_exists
		for i=0, CountParams(obj, fx_idx)-1 do
		local ret, active = GetParm(obj, fx_idx, 'param.'..i..'.mod.active')
		parm_mod_exists = parm_mod_exists or ret
			if active == '1' then toggle_off = 1 break end
		end
		if not parm_mod_exists then return end -- no enabled parameter modulation
	r.Undo_BeginBlock()
		for i=0, CountParams(obj, fx_idx)-1 do
		local ret, active = GetParm(obj, fx_idx, 'param.'..i..'.mod.active')
			if ret then -- param modulation link exists
			create_guard_envelopes(obj, fx_idx, nil, i) -- fx_chunk is nil, parm_idx is i // runs with each toggle pass even though once is enough, but there's no way to query whether envelope already existed for the parameter
				if not toggle_off and not excluded:match('"'..i..'"') then -- toggle to On, because extended state is stored when toggling to Off
				SetParm(obj, fx_idx, 'param.'..i..'.mod.active', '1')
				elseif toggle_off then
					if active == '0' then -- already Off
					excluded = excluded..'"'..i..'"' -- enclosing within quotes to securely remove, otherwise removing 1 may result in its removal from 10+, 21 etc.
					else
					SetParm(obj, fx_idx, 'param.'..i..'.mod.active', '0')
					end
				end
			end
		end
	end

-- store indices of parameters already bypassed when the script toggles their links to Off 
-- to prevent their toggling to On later,
-- AND clear their list after toggling back to On because they're only needed as long as 
-- parameter modulation is bypassed in order to keep bypassed parameter modulation links 
-- which were bypassed originally, because being left intact the list may produce false positives
excluded = toggle_off and #excluded > 0 and excluded or not toggle_off and ''
	if excluded then
	GetSetExtState(obj, 'P_EXT:'..GUID..'_excluded_param', excluded, true) -- is set true
	end

r.Undo_EndBlock('Toggle all parameter modulation in focused FX to '..(toggle_off and 'Off' or 'On'), -1)

return 1

end



local retval, tr_num, tr, itm_num, item, take_num, take, fx_num, mon_fx, fx_alias, fx_name, fx_GUID, bypassed, offline, is_input_fx, is_cont_fx, is_cont = GetFocusedFX()

	if retval == 0 and not mon_fx or not retval or not fx_name then
	Error_Tooltip('\n\n no focused fx \n\n', 1, 1) -- caps, spaced true
	return r.defer(no_undo)
	end

	-- undo point is created inside the function
	if not Toggle_Parameter_Modul_All_Parameters(take or tr, fx_num) -- take takes precedence because when take is valid track is valid as well and being placed first will produce false positive
	then
	Error_Tooltip('\n\n no parameter modulation \n\n', 1, 1) -- caps, spaced true
	return r.defer(no_undo)
	end

