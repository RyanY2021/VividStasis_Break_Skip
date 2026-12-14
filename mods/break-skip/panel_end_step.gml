// Break Skip mod: End Step of the song panel (o_songselect_newconfirm).
// On the panel's first frame, when the panel belongs to Rhythm Play, its
// BEGIN SONG is made to mark the song it starts (see
// vsmod_break_skip_panel_setup). Only a marked song can be skipped through.
if (!variable_instance_exists(id, "vsmod_break_skip_checked"))
{
    vsmod_break_skip_checked = true;
    vsmod_break_skip_panel_setup();
}
