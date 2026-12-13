ds_list_destroy(impact_lines);
if (object_index == oTank || object_index == oTankTop) {
    if (surface_exists(impact_surface)) surface_free(impact_surface);
}

if!(is_undefined(occluder)){
	occluder.Destroy();
}

