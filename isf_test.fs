/*
{
  "CATEGORIES" : [
    "Generator", "PATTERN", "Color"
  ],
  "ISFVSN" : "1",
  "INPUTS" : [
    {
      "NAME" : "thing",
      "TYPE" : "float",
      "DEFAULT" : 0.25
    },
  ],
  "CREDIT" : "by CURSORMINER"
}
*/



void main() {
	vec4 black = vec4(0.0, 0.0, 0.0, 1.0);
    vec4 white = vec4(1.0, 1.0, 1.0, 1.0);

	gl_FragColor = thing > 0.5 ? black : white;
}
