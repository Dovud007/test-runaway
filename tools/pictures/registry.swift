/// Время суток и слой: all — всё сразу, object — только предмет, front и hills — сугробы и дальние холмы, ground — только снег с тенью,
/// arm, hat, iris, lids — рука, цилиндр, радужки и закрытые веки снеговика отдельно, чтобы они двигались.
struct Look { let night: Bool; let layer: String }
// Имя сцены → функция. Новую сцену добавить сюда же.
let SCENES: [String: (Look) -> Scene] = ["sleigh": sceneSleigh, "snowman": sceneSnowman, "snowballs": sceneSnowballs, "snowball": sceneSnowball, "drift": sceneDrift, "meadow": sceneMeadow, "cap": sceneCap, "blossom": sceneBlossom, "beach": sceneBeach, "sandcap": sceneSandCap, "beachball": sceneBeachBall, "grove": sceneGrove, "leafcap": sceneLeafCap, "acorn": sceneAcorn, "leaf": sceneLeaf, "icon": sceneIcon]
