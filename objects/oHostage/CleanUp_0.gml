// A team change can remove a hostage outside the active camera region.
instance_activate_object(Legs);
instance_activate_object(HeadHB);
instance_activate_object(BodyHB);
instance_activate_object(ArmHB);
if (instance_exists(Legs)) instance_destroy(Legs);
if (instance_exists(HeadHB)) instance_destroy(HeadHB);
if (instance_exists(BodyHB)) instance_destroy(BodyHB);
if (instance_exists(ArmHB)) instance_destroy(ArmHB);

if (surface_exists(body_surface)) surface_free(body_surface);

if (follow_path != -1) path_delete(follow_path);
if (follow_grid != -1) mp_grid_destroy(follow_grid);
