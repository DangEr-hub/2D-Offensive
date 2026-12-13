// Druha faze: po zadosti o GC uz probehly dva snimky hry.
if (shutdown_gc_pending) {
    shutdown_trace("Exit alarm: two frames after GC request; stats=" + json_stringify(gc_get_stats()));
    shutdown_trace("Exit alarm: calling game_end after GC frames");
    game_end();
    exit;
}

// Callback tlacitka uz dobehl, takze nyni muzeme bezpecne odstranit jeho GUI.
shutdown_trace("Exit alarm: begin, pause=" + string(PauseMenu));
instance_activate_all();
shutdown_trace("Exit scene: instances=" + string(instance_count) + ", bots=" + string(instance_number(oBot))
    + ", weapons=" + string(instance_number(oWeapon)) + ", tracers=" + string(instance_number(oBulletTracer)));
shutdown_trace("Exit effects: particles=" + string(global.DrawParticles) + ", fog=" + string(global.draw_fog)
    + ", fog instances=" + string(instance_number(oFog)) + ", smoke tiles=" + string(instance_number(oSmokeTile)));
shutdown_trace("Exit camera culling=" + string(global.instance_culling));
shutdown_trace("Exit alarm: before GUI destroy");
with (objZUIMain) zui_destroy();
shutdown_trace("Exit alarm: GUI destroyed");
audio_stop_all();
shutdown_trace("Exit alarm: audio stopped");
// Snimek pauzy uvolnime jeste pred ukoncenim grafickeho vystupu Runneru.
if (BackGround >= 0 && surface_exists(BackGround)) {
    shutdown_trace("Exit alarm: freeing pause surface " + string(surface_get_width(BackGround)) + "x" + string(surface_get_height(BackGround)));
    surface_free(BackGround);
}
BackGround = -1;
shutdown_trace("Exit alarm: pause surface released; GC stats=" + json_stringify(gc_get_stats()));
// gc_collect pouze naplanuje sber na konec snimku. game_end nesmi nasledovat hned.
gc_collect();
shutdown_gc_pending = true;
alarm[11] = 2;
shutdown_trace("Exit alarm: GC requested; waiting two frames");
