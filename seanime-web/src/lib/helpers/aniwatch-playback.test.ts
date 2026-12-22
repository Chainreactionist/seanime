import { expect, test } from "vitest"
import { dialogueFirst, dubFirst, englishCaptions, japaneseFirst, prefersDub } from "./aniwatch-playback"
import { isTrackLanguageMatch } from "./language"

test("choose English by default and Japanese if the dub is missing", () => {
    const select = (value: string, tracks: string[]) =>
        value.split(",").map(pref => tracks.find(language => isTrackLanguageMatch({ language }, pref))).find(Boolean)
    expect(prefersDub(dubFirst)).toBe(true)
    expect(prefersDub(japaneseFirst)).toBe(false)
    expect(select(dubFirst, ["jpn", "eng"])).toBe("eng")
    expect(select(dubFirst, ["jpn"])).toBe("jpn")
    expect(select(japaneseFirst, ["en", "ja"])).toBe("ja")
    expect(select(englishCaptions, ["es", "en-US"])).toBe("en-US")
})

test("prefer dialogue without removing signs or changing original track order", () => {
    const tracks = [{ title: "Signs & Songs" }, { forced: true }, { label: "English CC" }]
    expect(dialogueFirst(tracks)[0]).toBe(tracks[2])
    expect(dialogueFirst(tracks.slice(0, 1))[0].title).toBe("Signs & Songs")
    expect(tracks[0].title).toBe("Signs & Songs")
})
