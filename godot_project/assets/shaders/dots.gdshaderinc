// Coming and going in dots: each dot of the screen shows all of it or nothing, so nobody is ever see-through.
#ifdef COMES_AND_GOES
instance uniform float gone : instance_index(6) = 0.0; // 0 is all there, 1 is nothing. After the six marks of person.gdshaderinc: hair and skin of one body have to look in the same place.
#define DOTS if (fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) < gone) discard;
#else
#define DOTS
#endif
