import Foundation

nonisolated struct BonkerDossier: Equatable, Sendable {
    let moves: String
    let caution: String
    let reactions: [TroopOrderId: String]
}

nonisolated enum BonkerDossiers {
    static let byId: [BonkerId: BonkerDossier] = [
        .grumple: BonkerDossier(
            moves: "Marches at a steady clip and scraps whoever steps into fist range.",
            caution: "A safe pick in any lane. A specialist can still outfight him on their own terms.",
            reactions: [
                .aggressive: "Spots a fight from farther away, charges in early, then gets back on the path.",
                .neutral: "Follows the path you drew. Stops to punch anyone met along the way, then keeps marching.",
                .supportive: "Stays near allies and steps in when something gets close, especially threats on your shooters.",
            ]
        ),
        .plonker: BonkerDossier(
            moves: "Waddles slowly and knocks one enemy back with each shell shove.",
            caution: "Easy to walk around or shoot from far away if the flanks are open.",
            reactions: [
                .aggressive: "Heads for the nearest scrap and shoves the front line backward.",
                .neutral: "Holds the path you drew and bumps anyone who meets the shell.",
                .supportive: "Plants beside ranged allies and intercepts threats before they reach the back line.",
            ]
        ),
        .pricklet: BonkerDossier(
            moves: "Hangs back and fires spines down a clear lane. Walls block the shots.",
            caution: "Fragile up close. Fast flankers and swarms fold a Pricklet that gets rushed.",
            reactions: [
                .steady: "Shoots anything in range, then creeps forward along the path between shots.",
                .burst: "Dumps a quick 3-shot spine volley, then reloads longer before the next burst.",
                .hold: "Walks to the end of the path and anchors there. Shoots threats in range and does not chase.",
            ]
        ),
        .splort: BonkerDossier(
            moves: "Wobbles into a crowd and spins, hitting everyone nearby.",
            caution: "Spread-out enemies waste the splash. Drop Splort where foes have to clump.",
            reactions: [
                .aggressive: "Spins into the nearest clump early, then returns to the path after the fight.",
                .neutral: "Follows the path and whirls on anyone who bunches up along it.",
                .supportive: "Stays with the group and splashes whatever piles onto nearby allies.",
            ]
        ),
        .bonklet: BonkerDossier(
            moves: "A fast pack of headbutts. Strong together, easy to splash when they clump.",
            caution: "Each Bonklet is fragile. Corridors and area attacks chew through the pack.",
            reactions: [
                .aggressive: "Sprints at the first fight and tries to slip past tanks toward the back line.",
                .neutral: "Runs the path as a noisy pack, headbutting whoever they bump, then keeps going.",
                .supportive: "Swarms around allies and piles onto nearby threats instead of racing ahead.",
            ]
        ),
    ]

    static func dossier(for id: BonkerId) -> BonkerDossier { byId[id]! }
}
