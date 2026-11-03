//lighting.Update(0, 0, room_width, room_height);
//lighting.Draw(0, 0);
//Update the lighting
lighting.SetAmbientColor(ambient_color);
var camera_width = camera_get_view_width(CAM);
var camera_height = camera_get_view_height(CAM);
// Úhlopříčka kamery pokryje její výřez i při náklonu způsobeném shake efektem.
var light_size = ceil(point_distance(0, 0, camera_width, camera_height)) + 4;
var light_x = camera_get_view_x(CAM) + (camera_width - light_size) * 0.5;
var light_y = camera_get_view_y(CAM) + (camera_height - light_size) * 0.5;
if(lighting.surfaceWidth != light_size || lighting.surfaceHeight != light_size){
	lighting.SetSurfaceDimensions(light_size, light_size);
}
lighting.Update(light_x, light_y, light_size, light_size);

//Draw onto the application surface via the camera
lighting.Draw(light_x, light_y, light_size, light_size, 1 - intensity);

