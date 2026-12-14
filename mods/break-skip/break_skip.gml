// Break Skip mod: core functions (global script "vsmod_break_skip").
//
// Plain GML compiled into data.win. "// @if FLAG" lines are handled by the mod
// loader (tools/mods/apply_mods.csx); the flags are defined in mod.json.
//
// What it does:
//   * In a song started from the Rhythm Play song panel, every long stretch
//     without notes (a story scene in the middle of a song, a long intro) can
//     be skipped with SPACE, as in osu!. A small "SPACE SKIP" prompt shows
//     while a skip is possible.
//   * A skip does not cut: the music fades out, the song runs forward along an
//     eased curve (it speeds up, then slows down again), and the music fades
//     back in. The song lands a little before the next note.
//   * The song really plays through the skipped part, only very fast, so every
//     chart event and scene step in it still happens, in order: backgrounds,
//     scroll changes and text boxes are in the state they would be in anyway.
//   * Nothing about the play changes: no note is skipped, so the score and
//     what is recorded are the same as without the skip.
//
// Only this script and three new events are added (see mod.json); none of the
// game's own code is edited.

// ---------------------------------------------------------------- settings
// Times are real seconds. At another song speed (the Song Speed mod) the same
// real times are kept.
global.vsmod_break_skip_key = vk_space;    // the key that skips
global.vsmod_break_skip_key_name = "SPACE"; // its name in the prompt
global.vsmod_break_skip_min_break = 10;    // shortest stretch without notes that can be skipped
global.vsmod_break_skip_lead_in = 0.6;     // after the last note (or the song's start) before the skip is offered
global.vsmod_break_skip_clearance = 2.5;   // left before the next note after a skip
global.vsmod_break_skip_min_saved = 3;     // the skip is offered while it would save at least this much
global.vsmod_break_skip_fade_out = 0.15;   // music fade-out before the song runs forward
global.vsmod_break_skip_fade_in = 0.6;     // music fade-in after it
global.vsmod_break_skip_dim = 0.6;         // how dark the screen gets while the song runs forward (0..1)

global.vsmod_break_skip_armed = undefined; // set by BEGIN SONG: { song_id, after_song }

// ------------------------------------------------------------------ panel

// True when this song panel (o_songselect_newconfirm) belongs to Rhythm Play.
function vsmod_break_skip_panel_is_rhythm_play()
{
    if (room != scene_songselect_old)
    {
        return false;
    }
    if (!variable_instance_exists(id, "songselect") || !instance_exists(songselect))
    {
        return false;
    }
    if (songselect.object_index != o_songselect_main)
    {
        return false;
    }
    if (variable_instance_exists(songselect, "bossbar_max") && songselect.bossbar_max > 0)
    {
        return false;
    }
    // Songs played for a Nexus boss bar.
    if (variable_global_exists("bossindex") && global.bossindex > -1)
    {
        return false;
    }
    if (variable_global_exists("multiplayerLobby") && global.multiplayerLobby)
    {
        return false;
    }
    if (variable_instance_exists(id, "betweenspace_mode") && betweenspace_mode)
    {
        return false;
    }
    return true;
}

// End Step of the song panel, first frame only: BEGIN SONG of a Rhythm Play
// panel marks the song it starts.
function vsmod_break_skip_panel_setup()
{
    if (!vsmod_break_skip_panel_is_rhythm_play() || !variable_instance_exists(id, "on_confirm"))
    {
        return;
    }
    var _confirm = on_confirm;
    on_confirm = method({ vsmod_panel: id, vsmod_confirm: _confirm }, function()
    {
        vsmod_break_skip_arm(vsmod_panel);
        vsmod_confirm();
    });
}

function vsmod_break_skip_arm(_panel)
{
    global.vsmod_break_skip_armed = { song_id: _panel.song.song_id, after_song: undefined };
}

// ------------------------------------------------------------------ gameplay

// True when the song being played was started by BEGIN SONG of the Rhythm Play
// panel: its first start takes the mark, so that a retry (pause menu or the
// quick-restart key) keeps it; any other start of a song drops it. Soundscan,
// courses, story songs, Nexus boss-bar songs, multiplayer and the
// Betweenspace / Shatter modes never qualify.
function vsmod_break_skip_play_is_rhythm_play()
{
    var _armed = global.vsmod_break_skip_armed;
    if (!is_struct(_armed))
    {
        return false;
    }
    var _ok = _armed.song_id == global.song_id_last
        && !global.in_soundscan && !global.course_mode && !global.in_betweenspace && !global.song_shatter
        && !(variable_global_exists("multiplayerLobby") && global.multiplayerLobby)
        && !(variable_global_exists("bossindex") && global.bossindex > -1)
        && is_struct(global.room_after_song) && global.room_after_song.clear == scene_songselect_old;
    if (_ok && (_armed.after_song == undefined || _armed.after_song == global.room_after_song))
    {
        // Bind to this start_song call.
        _armed.after_song = global.room_after_song;
        return true;
    }
    global.vsmod_break_skip_armed = undefined;
    return false;
}

// False while a skip must not be offered even in a play that has the mod.
function vsmod_break_skip_allowed()
{
    // The first-time story version of "acta est fabula, plaudite" stops the
    // song for scenes the player reads at their own pace.
    if (variable_global_exists("plaudite_true_ending") && global.plaudite_true_ending)
    {
        return false;
    }
    return true;
}

// True when the music plays through the game's own precise audio engine (the
// conductor reads the song time from it), false with GameMaker audio (the
// conductor counts the time itself).
function vsmod_break_skip_native_audio()
{
// @if precise_audio
    return !global.op_use_gamemaker_audio;
// @else
    return false;
// @endif
}

// Runs as the conductor (cc). The stretches without notes of this chart that
// are long enough to skip, in song milliseconds: [{ from, to }, ...], where
// "from" is the end of the last note before the stretch (0 for the intro) and
// "to" the start of the next note. Mines count as notes.
function vsmod_break_skip_find_breaks()
{
    var _min = global.vsmod_break_skip_min_break * 1000 * max(song_speed, 0.01);
    var _starts = [];
    var _holds = [];
    for (var _l = 0; _l < array_length(lanes); _l++)
    {
        var _notes = lanes[_l].notes;
        var _count = array_length(_notes);
        for (var _n = 0; _n < _count; _n++)
        {
            var _note = _notes[_n];
            array_push(_starts, _note.ms);
            if (is_numeric(_note.holdEnd) && _note.holdEnd > _note.ms)
            {
                array_push(_holds, _note);
            }
        }
    }
    array_sort(_starts, true);
    var _found = [];
    var _from = 0;
    var _total = array_length(_starts);
    for (var _i = 0; _i < _total; _i++)
    {
        var _to = _starts[_i];
        if ((_to - _from) >= _min)
        {
            array_push(_found, { from: _from, to: _to });
        }
        _from = max(_from, _to);
    }
    // A hold that is still held when a stretch begins: the stretch begins where
    // the hold ends. (No note starts inside a stretch, so only holds that start
    // before it can reach into it.)
    var _nfound = array_length(_found);
    if (_nfound > 0)
    {
        var _nholds = array_length(_holds);
        for (var _h = 0; _h < _nholds; _h++)
        {
            var _hold = _holds[_h];
            for (var _b = 0; _b < _nfound; _b++)
            {
                var _br = _found[_b];
                if (_hold.ms <= _br.from && _hold.holdEnd > _br.from)
                {
                    _br.from = min(_hold.holdEnd, _br.to);
                }
            }
        }
    }
    var _breaks = [];
    for (var _k = 0; _k < _nfound; _k++)
    {
        if ((_found[_k].to - _found[_k].from) >= _min)
        {
            array_push(_breaks, _found[_k]);
        }
    }
    return _breaks;
}

// Runs as the conductor on its first Step: the state of this play, or
// undefined when the song was not started from Rhythm Play. The state lives on
// the conductor, so a retry starts clean.
function vsmod_break_skip_begin()
{
    if (!vsmod_break_skip_play_is_rhythm_play())
    {
        return undefined;
    }
    var _state =
    {
        breaks: vsmod_break_skip_find_breaks(),
        index: 0,     // the stretch the song is in or coming to
        phase: 0,     // 0 playing, 1 music fading out, 2 running forward, 3 music fading in
        timer: 0,     // real seconds in this phase
        target: 0,    // where the skip lands (song seconds)
        from: 0,      // the run forward: start and end (song seconds) ...
        to: 0,
        duration: 0,  // ... and how long it takes (real seconds)
        prompt: 0,    // how far the prompt is shown (0..1, eased)
        shown: 0,     // real seconds the prompt has been up
        left: 0,      // share of the time to press the key that is left (0..1)
        dim: 0        // how far the screen is dimmed (0..1, eased)
    };
    return _state;
}

// Step of the conductor (cc): after its Begin Step has moved the song on.
function vsmod_break_skip_step()
{
    if (!variable_instance_exists(id, "vsmod_bs"))
    {
        vsmod_bs = vsmod_break_skip_begin();
    }
    var _s = vsmod_bs;
    if (!is_struct(_s) || global.paused)
    {
        return;
    }
    var _dt = min(delta_time / 1000000, 0.05);
    var _rate = max(song_speed, 0.01);

    var _nbreaks = array_length(_s.breaks);
    while (_s.index < _nbreaks && currentms >= _s.breaks[_s.index].to)
    {
        _s.index++;
    }

    var _can = false;
    if (_s.phase == 0 && _s.index < _nbreaks && !prepaused && !done && vsmod_break_skip_allowed())
    {
        var _br = _s.breaks[_s.index];
        var _open = _br.from + (global.vsmod_break_skip_lead_in * 1000 * _rate);
        var _target = _br.to - (global.vsmod_break_skip_clearance * 1000 * _rate);
        if (currentms >= _open && (_target - currentms) >= (global.vsmod_break_skip_min_saved * 1000 * _rate))
        {
            _can = true;
            _s.left = clamp((_target - currentms) / max(_target - _open, 1), 0, 1);
            _s.shown += _dt;
            if (keyboard_check_pressed(global.vsmod_break_skip_key))
            {
                _can = false;
                _s.phase = 1;
                _s.timer = 0;
                _s.target = _target / 1000;
                vsmod_break_skip_music_volume(0, global.vsmod_break_skip_fade_out);
            }
        }
    }
    if (!_can && _s.prompt < 0.02)
    {
        // The prompt has faded away: the next one starts fully shown.
        _s.shown = 0;
    }

    switch (_s.phase)
    {
        case 1:
            _s.timer += _dt;
            if (_s.timer >= global.vsmod_break_skip_fade_out)
            {
                vsmod_break_skip_start_run(_s, _rate);
            }
            break;
        case 2:
            vsmod_break_skip_run(_s, _dt, _rate);
            break;
        case 3:
            _s.timer += _dt;
            if (_s.timer >= global.vsmod_break_skip_fade_in)
            {
                _s.phase = 0;
            }
            break;
    }

    // The prompt and the dimming ease in and out on their own.
    _s.prompt += ((_can ? 1 : 0) - _s.prompt) * (1 - exp(-_dt * 12));
    var _dim = (_s.phase == 1 || _s.phase == 2) ? 1 : 0;
    _s.dim += (_dim - _s.dim) * (1 - exp(-_dt * 9));
}

// The music has faded out: plan the run forward from where the song is now.
function vsmod_break_skip_start_run(_s, _rate)
{
    _s.from = cpos;
    _s.to = _s.target;
    _s.timer = 0;
    // Real seconds of song to pass. The run takes 0.7 to 1.4 seconds: longer
    // for a longer stretch, so it never looks like a cut.
    var _distance = (_s.to - _s.from) / _rate;
    _s.duration = clamp(0.7 + (0.012 * _distance), 0.7, 1.4);
    if (_distance <= _s.duration)
    {
        // The song has already got there (something else moved it on).
        vsmod_break_skip_land(_s, false);
        return;
    }
    _s.phase = 2;
    vsmod_break_skip_music_volume(0, 0);
}

// One frame of the run forward. The song time follows
//     from + rate * t + (to - from - rate * duration) * ease(t / duration)
// with ease = smootherstep, whose speed is 0 at both ends: the run starts and
// ends at the song's normal speed and is fastest in the middle.
function vsmod_break_skip_run(_s, _dt, _rate)
{
    _s.timer += _dt;
    var _t = min(_s.timer, _s.duration);
    var _u = _t / _s.duration;
    var _ease = _u * _u * _u * ((_u * ((_u * 6) - 15)) + 10);
    var _time = _s.from + (_rate * _t) + ((_s.to - _s.from - (_rate * _s.duration)) * _ease);
    // Never backwards: if a frame took long, or the chart itself moved the song
    // on, go on from where the song is.
    _time = max(_time, cpos);
    if (_u >= 1 || _time >= _s.to)
    {
        vsmod_break_skip_land(_s, true);
        return;
    }
    vsmod_break_skip_seek(_time);
    vsmod_break_skip_music_volume(0, 0);
}

// The end of a skip: the music comes back and the song plays on. _moved says
// whether the run forward moved the song.
function vsmod_break_skip_land(_s, _moved)
{
    if (_moved)
    {
        if (vsmod_break_skip_native_audio())
        {
            if (cpos < _s.to)
            {
                vsmod_break_skip_seek(_s.to);
            }
        }
        else
        {
            // Put the music where the song is; from there the conductor follows
            // the music again.
            cpos = max(cpos, _s.to);
            audio_prev = cpos;
            lagback_time = infinity;
            if (audio_is_playing(playback))
            {
                audio_sound_set_track_position(playback, cpos);
            }
        }
    }
    vsmod_break_skip_music_volume(global.op_music_volume, global.vsmod_break_skip_fade_in);
    _s.phase = 3;
    _s.timer = 0;
}

// Runs as the conductor: moves the song to _time (song seconds) during a run
// forward. The game's Begin Step then runs every chart event and scene step up
// to that time, as it does for any frame.
function vsmod_break_skip_seek(_time)
{
// @if precise_audio
    if (!global.op_use_gamemaker_audio)
    {
        // The conductor reads the song time from the audio engine.
        precise_audio_set_time(_time);
        return;
    }
// @endif
    // GameMaker audio: the conductor counts the time itself and takes the
    // music's position only when it is past audio_prev. The music is moved
    // once, at the end of the run.
    cpos = _time;
    audio_prev = infinity;
}

// Runs as the conductor: fades the music to _volume over _seconds.
function vsmod_break_skip_music_volume(_volume, _seconds)
{
// @if precise_audio
    if (!global.op_use_gamemaker_audio)
    {
        if (_seconds > 0)
        {
            precise_audio_set_volume(_volume, _seconds);
        }
        else
        {
            precise_audio_set_volume(_volume);
        }
        return;
    }
// @endif
    if (audio_is_playing(playback))
    {
        audio_sound_gain(playback, _volume, _seconds * 1000);
    }
}

// ------------------------------------------------------------------ drawing

// Draw GUI End of the conductor: the dimming during a skip and the prompt,
// over everything else of the song screen.
function vsmod_break_skip_draw()
{
    if (!variable_instance_exists(id, "vsmod_bs") || !is_struct(vsmod_bs) || global.paused)
    {
        return;
    }
    var _s = vsmod_bs;
    if (_s.dim < 0.004 && _s.prompt < 0.004)
    {
        return;
    }
    // The song screen is laid out for a 320x180 GUI; follow the GUI if the
    // game has it at another size.
    var _scale = display_get_gui_width() / 320;
    if (_scale != 1)
    {
        matrix_set(matrix_world, matrix_build(0, 0, 0, 0, 0, 0, _scale, _scale, 1));
    }
    if (_s.dim >= 0.004)
    {
        draw_sprite_stretched_ext(sp_pixel, 0, 0, 0, 320, 180, c_black, _s.dim * global.vsmod_break_skip_dim);
    }
    if (_s.prompt >= 0.004)
    {
        vsmod_break_skip_draw_prompt(_s);
    }
    if (_scale != 1)
    {
        matrix_set(matrix_world, matrix_build_identity());
    }
    draw_set_default();
}

// The prompt: a key cap and the word SKIP on a dark plate above the text box
// area, with a line under them that runs out as the time to skip runs out.
// After four seconds it turns faint, so it does not sit on the scene.
function vsmod_break_skip_draw_prompt(_s)
{
    draw_set_font(global.default_font);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    var _key = global.vsmod_break_skip_key_name;
    var _word = "SKIP";
    var _keyw = string_width(_key) + 6;
    var _w = 4 + _keyw + 5 + string_width(_word) + 5;
    var _h = 15;
    var _x = 160 - floor(_w / 2);
    var _y = 103 + round((1 - _s.prompt) * 4);
    var _alpha = _s.prompt * lerp(1, 0.4, clamp((_s.shown - 4) / 0.6, 0, 1));
    draw_sprite_stretched_ext(sp_pixel, 0, _x, _y, _w, _h, c_black, _alpha * 0.65);
    draw_sprite_stretched_ext(sp_pixel, 0, _x + 4, _y + 2, _keyw, 11, c_white, _alpha);
    draw_set_alpha(_alpha);
    draw_set_color(c_black);
    draw_text(_x + 7, _y + 3, _key);
    draw_set_color(c_white);
    draw_text(_x + 4 + _keyw + 5, _y + 3, _word);
    draw_sprite_stretched_ext(sp_pixel, 0, _x, _y + _h, max(1, round(_w * _s.left)), 1, c_white, _alpha * 0.85);
}
