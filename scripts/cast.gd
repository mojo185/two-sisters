class_name Cast
## Names and colours. The sisters' names appear only here, so renaming them
## is a one-line change.

const OLDEST := 0
const YOUNGEST := 1

const NAMES: Array[String] = ["Emilie", "Juliette"]
const COLORS: Array[Color] = [Color("3fb6a0"), Color("ff6f91")]

const SPEAKER_COLORS := {
	"Zap": Color("8fd3ff"),
	"Bobbel": Color("e0b080"),
	"Mevrouw Munt": Color("ffd257"),
	"Rik": Color("b79cff"),
	"Ridder Roderik": Color("cfd8e3"),
}


static func color_of(speaker: String) -> Color:
	var i := NAMES.find(speaker)
	if i >= 0:
		return COLORS[i]
	return SPEAKER_COLORS.get(speaker, Color.WHITE)
