/*! Computes a point on the near clipping plane for a camera defined using a
	homogeneous transform.
	\param ray_tex_coord The screen-space location of the point in a coordinate
		frame where the left top of the viewport is (0, 0), the right top is
		(1, 0) and the right bottom (1, 1).
	\param proj_to_world_space The projection to world space transform of
		the camera (to be multiplied from the left).
	\return The ray origin on the near clipping plane in world space.*/
vec3 get_camera_ray_origin_old(vec2 ray_tex_coord, mat4 proj_to_world_space) {
	vec4 pos_0_proj = vec4(2.0 * ray_tex_coord - vec2(1.0), 0.0, 1.0);
	vec4 pos_0_world = proj_to_world_space * pos_0_proj;
	return pos_0_world.xyz / pos_0_world.w;
}


/*! Computes a ray direction for a camera defined using a homogeneous
	transform.
	\param ray_tex_coord The screen-space location of the point in a coordinate
		frame where the left top of the viewport is (0, 0), the right top is
		(1, 0) and the right bottom (1, 1).
	\param world_to_proj_space The world to projection space transform of the
		camera (to be multiplied from the left).
	\return The normalized world-space ray direction for the camera ray.*/
vec3 get_camera_ray_direction_old(vec2 ray_tex_coord, mat4 world_to_proj_space) {
	vec2 dir_proj = 2.0 * ray_tex_coord - vec2(1.0);
	vec3 ray_dir;
	// This implementation is a bit fancy. The code is automatically generated
	// but the derivation goes as follows: Construct Pluecker coordinates of
	// the ray in projection space, transform those to world space, then take
	// the intersection with the plane at infinity. Of course, the parts that
	// only operate on world_to_proj_space could be pre-computed, but 24 fused
	// multiply-adds is not so bad and I like how broadly applicable this
	// implementation is.
	ray_dir.x =  (world_to_proj_space[1][1] * world_to_proj_space[2][3] - world_to_proj_space[1][3] * world_to_proj_space[2][1]) * dir_proj.x;
	ray_dir.x += (world_to_proj_space[1][3] * world_to_proj_space[2][0] - world_to_proj_space[1][0] * world_to_proj_space[2][3]) * dir_proj.y;
	ray_dir.x +=  world_to_proj_space[1][0] * world_to_proj_space[2][1] - world_to_proj_space[1][1] * world_to_proj_space[2][0];
	ray_dir.y =  (world_to_proj_space[0][3] * world_to_proj_space[2][1] - world_to_proj_space[0][1] * world_to_proj_space[2][3]) * dir_proj.x;
	ray_dir.y += (world_to_proj_space[0][0] * world_to_proj_space[2][3] - world_to_proj_space[0][3] * world_to_proj_space[2][0]) * dir_proj.y;
	ray_dir.y +=  world_to_proj_space[0][1] * world_to_proj_space[2][0] - world_to_proj_space[0][0] * world_to_proj_space[2][1];
	ray_dir.z =  (world_to_proj_space[0][1] * world_to_proj_space[1][3] - world_to_proj_space[0][3] * world_to_proj_space[1][1]) * dir_proj.x;
	ray_dir.z += (world_to_proj_space[0][3] * world_to_proj_space[1][0] - world_to_proj_space[0][0] * world_to_proj_space[1][3]) * dir_proj.y;
	ray_dir.z +=  world_to_proj_space[0][0] * world_to_proj_space[1][1] - world_to_proj_space[0][1] * world_to_proj_space[1][0];
	return normalize(ray_dir);
}


/*! Returns a point on the near clipping plane for a camera with the given clip
	to world space transform. When clip_space_xy is the point is at the left top
	of the viewport, for it is at the right bottom (at least with default Vulkan
	behavior).*/
vec3 get_camera_ray_origin(vec2 clip_space_xy, mat4 clip_to_world) {
	// Use -1 for old OpenGL conventions
	float z_n = 0.0;
	vec4 n_c = vec4(clip_space_xy, z_n, 1.0);
	vec4 n_w = clip_to_world * n_c;
	return n_w.xyz / n_w.w;
}


//! Do not use this, it is numerically unstable.
vec3 get_camera_ray_direction_bad(vec2 clip_space_xy, mat4 clip_to_world) {
	// Use -1 for old OpenGL conventions
	float z_n = 0.0;
	vec4 n_c = vec4(clip_space_xy, z_n, 1.0);
	vec4 n_w = clip_to_world * n_c;
	vec3 n = n_w.xyz / n_w.w;
	vec4 f_c = vec4(clip_space_xy, 1.0, 1.0);
	vec4 f_w = clip_to_world * f_c;
	vec3 f = f_w.xyz / f_w.w;
	vec3 d = f - n;
	return normalize(d);
}


/*! Returns a normalized ray direction for a camera ray of a camera with the
	given world to clip space transform. The meaning of clip_space_xy is as in
	get_camera_ray_origin().*/
vec3 get_camera_ray_direction_cross(vec2 clip_space_xy, mat4 world_to_clip) {
	vec3 mx = transpose(world_to_clip)[0].xyz;
	vec3 my = transpose(world_to_clip)[1].xyz;
	vec3 mw = transpose(world_to_clip)[3].xyz;
	float x = clip_space_xy.x;
	float y = clip_space_xy.y;
	vec3 u = fma(vec3(-x), mw, mx);
	vec3 v = fma(vec3(-y), mw, my);
	vec3 d = cross(u, v);
	return normalize(d);
}


/*! Returns a normalized ray direction for a camera ray. my_mw, mw_mx and mx_my
	are precomputed cross products for the first three entries of row vectors
	of the world to clip space transformation matrix. The meaning of
	clip_space_xy is as in get_camera_ray_origin().*/
vec3 get_camera_ray_direction(vec2 clip_space_xy, vec3 my_mw, vec3 mw_mx, vec3 mx_my) {
	float x = clip_space_xy.x;
	float y = clip_space_xy.y;
	vec3 d = fma(vec3(y), mw_mx, fma(vec3(x), my_mw, mx_my));
	return normalize(d);
}


/*! Produces a camera ray ray_origin + t * ray_dir that starts at the near
	clipping plane for t=0 and ends at the far clipping plane for t=t_max.
	ray_dir is normalized and t_max is positive. The meaning of
	clip_space_xy is as in get_camera_ray_origin().*/
void get_camera_ray(out vec3 ray_origin, out vec3 ray_dir, out float t_max,
	vec2 clip_space_xy, mat4 world_to_clip, mat4 clip_to_world)
{
	// With old OpenGL conventions, use z_n=-1
	float z_n = 0.0;
	// Compute the ray origin
	vec4 n_c = vec4(clip_space_xy, z_n, 1.0);
	vec4 n_w = clip_to_world * n_c;
	float n_fac = 1.0 / n_w.w;
	ray_origin = n_w.xyz * n_fac;
	// Compute the unnormalized ray direction
	vec3 mx = transpose(world_to_clip)[0].xyz;
	vec3 my = transpose(world_to_clip)[1].xyz;
	vec3 mz = transpose(world_to_clip)[2].xyz;
	vec3 mw = transpose(world_to_clip)[3].xyz;
	float x = clip_space_xy.x;
	float y = clip_space_xy.y;
	vec3 u = fma(vec3(-x), mw, mx);
	vec3 v = fma(vec3(-y), mw, my);
	vec3 d = cross(u, v);
	// Compute the normalization factor for d
	float d_fac = inversesqrt(dot(d, d));
	// Compute the maximal ray parameter
	float num = 1.0 - z_n;
	float den = dot(mw - mz, d);
	t_max = -n_fac * num / (d_fac * den);
	// Handle negative signs
	d_fac = (t_max > 0.0) ? d_fac : -d_fac;
	t_max = abs(t_max);
	ray_dir = d * d_fac;
}
