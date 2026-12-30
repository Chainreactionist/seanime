import { SeaLink } from "@/components/shared/sea-link"
import { Button } from "@/components/ui/button"
import { useQuery } from "@tanstack/react-query"
import React from "react"

type Service = { site: string, url: string, type: string }

async function findServices(id: number, signal: AbortSignal): Promise<Service[]> {
    const response = await fetch("https://graphql.anilist.co/", {
        method: "POST",
        credentials: "omit",
        referrerPolicy: "no-referrer",
        signal,
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
            query: "query ($id: Int!) { Media(id: $id, type: ANIME) { externalLinks { site type url } } }",
            variables: { id },
        }),
    })
    if (!response.ok) throw new Error("Service lookup unavailable")
    const result = await response.json() as { data?: { Media?: { externalLinks?: Service[] } } }
    const links = result.data?.Media?.externalLinks
    if (!Array.isArray(links)) throw new Error("No listing")
    return links.flatMap(link => {
        if (link?.type !== "STREAMING" || !link.site || !URL.canParse(link.url)) return []
        const url = new URL(link.url)
        if (url.protocol === "http:") url.protocol = "https:"
        if (url.protocol !== "https:" || url.username || url.password) return []
        return [{ ...link, url: url.href }]
    })
}

export function StreamingLinks({ id, title }: { id: number, title: string }) {
    const { data, isFetching, isError, refetch } = useQuery({
        queryKey: ["aniwatch-streaming-links", id],
        queryFn: ({ signal }) => findServices(id, signal),
        enabled: false,
        retry: false,
        staleTime: 3600000,
    })
    const style = "inline-flex min-h-11 items-center rounded-full border border-[--border] px-4 py-2 text-sm font-medium hover:bg-[--subtle]"
    return (
        <section className="space-y-4 rounded-xl border border-[--border] bg-[--paper] p-4 sm:p-6">
            <div className="space-y-1">
                <h2 className="text-xl font-semibold">Watch online</h2>
                <p className="text-sm text-[--muted]">
                    No in-app provider is selected. Open a site to choose audio and captions.
                </p>
            </div>
            <div className="flex flex-wrap items-center gap-2">
                {title && <SeaLink
                    href={"https://tubitv.com/search/" + encodeURIComponent(title)}
                    target="_blank" rel="noopener noreferrer"
                    className="inline-flex min-h-11 items-center rounded-full bg-brand-600 px-4 py-2 text-sm font-semibold text-white hover:bg-brand-700"
                >Search Tubi ↗</SeaLink>}
                <SeaLink href="https://tubitv.com/explore/anime/dubbed" target="_blank" rel="noopener noreferrer" className={style}>
                    Free English dubs ↗
                </SeaLink>
                {!data && <Button size="md" rounded intent="gray-basic" className="min-h-11" loading={isFetching} onClick={() => refetch()}>
                    {isError ? "Retry AniList lookup" : "Find services on AniList"}
                </Button>}
            </div>
            {data && <div className="space-y-2">
                <p className="text-sm text-[--muted]">
                    {data.length ? "Listed by AniList. Availability varies by region and some services require a subscription." : "AniList lists no streaming links for this title."}
                </p>
                <div className="flex flex-wrap gap-2">
                    {data.map(link => <SeaLink key={link.url} href={link.url} target="_blank" rel="noopener noreferrer" className={style}>
                        {link.site} ↗
                    </SeaLink>)}
                </div>
            </div>}
        </section>
    )
}
