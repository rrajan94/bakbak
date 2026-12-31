import Testing
@testable import BakbakCore

struct FormattingTests {
    @Test(arguments: [
        ("Let's go with option a for now.", "Let's go with option A for now."),
        ("I prefer option b, but plan a is also fine...", "I prefer option B, but plan A is also fine..."),
        ("Let's plan a trip and type a message.", "Let's plan a trip and type a message."),
        ("Is there an option I missed?", "Is there an option I missed?"),
        ("ऑप्शन ए और ऑप्शन सी", "ऑप्शन A और ऑप्शन C"),
        ("चाय भी पी सी", "चाय भी पी सी"),
    ]) func optionLetters(text: String, expected: String) { #expect(capitalizingOptionLetters(text) == expected) }

    @Test(arguments: [ // the inputs are mostly what the speech models really wrote
        ("First, fix the login bug. Second, update the docs, third, deploy to staging. Tell me when it's done.",
         "1. Fix the login bug\n2. Update the docs\n3. Deploy to staging\nTell me when it's done."),
        ("Number one, fix the login bug, number two, update the docs.", "1. Fix the login bug\n2. Update the docs"),
        ("One, fix the login bug, two: update the docs, and three, deploy.", "1. Fix the login bug\n2. Update the docs\n3. Deploy"),
        ("1. Fix the bug, 2. Update the docs, 3. Deploy...", "1. Fix the bug\n2. Update the docs\n3. Deploy"),
        ("Today: point 1 fix the bug, point to update the docs, point 3 deploy.", "Today:\n1. Fix the bug\n2. Update the docs\n3. Deploy"),
        ("These are the list, milk, eggs, bread, and butter.", "These are the list:\n- Milk\n- Eggs\n- Bread\n- Butter"),
        ("Hi. I need to buy the following things: Milk, eggs and brown bread. Thanks!",
         "Hi. I need to buy the following things:\n- Milk\n- Eggs\n- Brown bread\nThanks!"),
        ("ye list hai: doodh, ande aur bread.", "ye list hai:\n- Doodh\n- Ande\n- Bread"),
    ]) func lists(text: String, expected: String) { #expect(makingLists(text) == expected) }

    @Test(arguments: [
        "I read the list, made some changes, fixed a bug, and left.",
        "First place went to Asha, second place to Ravi, third place to Meera.",
        "First, thank you for coming. Second, sorry for the delay.",
        "One, two, three, go!",
        "I bought milk, eggs, and bread.",
        "This is one of those things, you know, that takes time, and I think we should wait for it.",
        "The point one person made was good.",
        "These are the list.",
        "",
    ]) func ordinaryTextStaysAsItIs(text: String) { #expect(makingLists(text) == text) }

    @Test func correctionsWorkInsideLists() {
        #expect(Corrections(["backbook": "webhook"]).apply(to: "List:\n- Backbook\n- the backbook") == "List:\n- Webhook\n- the webhook")
    }
}
