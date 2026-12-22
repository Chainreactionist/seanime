import { MainSidebar } from "@/app/(main)/_features/navigation/main-sidebar"
import { useChangelogTourListener } from "@/app/(main)/_features/tour/changelog-tour.tsx"

import { useAnimeCollectionLoader } from "@/app/(main)/_hooks/anilist-collection-loader"
import { useAnimeLibraryCollectionLoader } from "@/app/(main)/_hooks/anime-library-collection-loader"
import { useMangaCollectionLoader } from "@/app/(main)/_hooks/manga-collection-loader"
import { useMissingEpisodesLoader } from "@/app/(main)/_hooks/missing-episodes-loader"
import { useAnimeCollectionListener } from "@/app/(main)/_listeners/anilist-collection.listeners"
import { useAuthEventListeners } from "@/app/(main)/_listeners/auth.listeners.ts"
import { useAutoDownloaderItemListener } from "@/app/(main)/_listeners/autodownloader.listeners"
import { useExtensionListener } from "@/app/(main)/_listeners/extensions.listeners"
import { useExternalPlayerLinkListener } from "@/app/(main)/_listeners/external-player-link.listeners"
import { useMangaListener } from "@/app/(main)/_listeners/manga.listeners"
import { useMiscEventListeners } from "@/app/(main)/_listeners/misc-events.listeners"
import { useSyncListener } from "@/app/(main)/_listeners/sync.listeners"
import { useTorrentStreamListener } from "@/app/(main)/entry/_containers/torrent-stream/_lib/handle-torrent-stream"
import { MangaPreferencesSync, MangaSourceRefreshSync } from "@/app/(main)/manga/_lib/manga-preferences-sync"
import { LoadingOverlayWithLogo } from "@/components/shared/loading-overlay-with-logo"
import { AppLayout, AppLayoutContent, AppLayoutSidebar, AppSidebarProvider } from "@/components/ui/app-layout"
import { usePathname, useRouter } from "@/lib/navigation"
import { __isElectronDesktop__ } from "@/types/constants"
import React from "react"
import { useServerStatus } from "../../_hooks/use-server-status"
import { useInvalidateQueriesListener } from "../../_listeners/invalidate-queries.listeners"
import { RateLimitLoader } from "../rate-limit-loader"
import { TopIndefiniteLoader } from "../top-indefinite-loader"

const MpvCoreLazyWrapper = React.lazy(() => import("@/app/(main)/_features/mpv-core/mpv-core-lazy-wrapper"))
const NativePlayerLazyWrapper = React.lazy(() => import("@/app/(main)/_features/native-player/native-player-lazy-wrapper"))

const ScanProgressBar = React.lazy(() => import("@/app/(main)/_features/anime-library/_containers/scan-progress-bar").then(m => ({ default: m.ScanProgressBar })))
const ScannerModal = React.lazy(() => import("@/app/(main)/_features/anime-library/_containers/scanner-modal").then(m => ({ default: m.ScannerModal })))
const ErrorExplainer = React.lazy(() => import("@/app/(main)/_features/error-explainer/error-explainer").then(m => ({ default: m.ErrorExplainer })))
const IssueReport = React.lazy(() => import("@/app/(main)/_features/issue-report/issue-report").then(m => ({ default: m.IssueReport })))
const LibraryExplorerDrawer = React.lazy(() => import("@/app/(main)/_features/library-explorer/library-explorer-drawer").then(m => ({ default: m.LibraryExplorerDrawer })))
const LibraryWatcher = React.lazy(() => import("@/app/(main)/_features/library-watcher/library-watcher").then(m => ({ default: m.LibraryWatcher })))
const MediaPreviewModal = React.lazy(() => import("@/app/(main)/_features/media/_containers/media-preview-modal").then(m => ({ default: m.MediaPreviewModal })))
const GlobalPlaylistManager = React.lazy(() => import("@/app/(main)/_features/playlists/_containers/global-playlist-manager").then(m => ({ default: m.GlobalPlaylistManager })))
const PlaylistListModal = React.lazy(() => import("@/app/(main)/_features/playlists/playlist-list-modal").then(m => ({ default: m.PlaylistListModal })))
const PluginManager = React.lazy(() => import("@/app/(main)/_features/plugin/plugin-manager").then(m => ({ default: m.PluginManager })))
const PluginWebviewSlot = React.lazy(() => import("@/app/(main)/_features/plugin/webview/plugin-webviews").then(m => ({ default: m.PluginWebviewSlot })))
const ManualProgressTracking = React.lazy(() => import("@/app/(main)/_features/progress-tracking/manual-progress-tracking").then(m => ({ default: m.ManualProgressTracking })))
const PlaybackManagerProgressTracking = React.lazy(() => import("@/app/(main)/_features/progress-tracking/playback-manager-progress-tracking").then(m => ({ default: m.PlaybackManagerProgressTracking })))
const SeaCommand = React.lazy(() => import("@/app/(main)/_features/sea-command/sea-command").then(m => ({ default: m.SeaCommand })))
const PlaybackPlayPill = React.lazy(() => import("@/app/(main)/entry/_containers/torrent-stream/playback-play-pill").then(m => ({ default: m.PlaybackPlayPill })))
const ChapterDownloadsDrawer = React.lazy(() => import("@/app/(main)/manga/_containers/chapter-downloads/chapter-downloads-drawer").then(m => ({ default: m.ChapterDownloadsDrawer })))
const Announcements = React.lazy(() => import("../announcements").then(m => ({ default: m.Announcements })))
const NakamaManager = React.lazy(() => import("../nakama/nakama-manager").then(m => ({ default: m.NakamaManager })))
const NakamaWatchPartyChat = React.lazy(() => import("../nakama/nakama-watch-party-chat").then(m => ({ default: m.NakamaWatchPartyChat })))
const NakamaWatchPartyChatProvider = React.lazy(() => import("../nakama/nakama-watch-party-chat").then(m => ({ default: m.NakamaWatchPartyChatProvider })))

export const MainLayout = ({ children }: { children: React.ReactNode }) => {
    const serverStatus = useServerStatus()

    return (
        <>
            <Loader />
            <OfflineRouteGuard />
            <MangaPreferencesSync />
            <MangaSourceRefreshSync />
            <TopIndefiniteLoader />
            <RateLimitLoader />

            <React.Suspense fallback={null}>
                <ScanProgressBar />
                <LibraryWatcher />
                <ScannerModal />
                <PlaylistListModal />
                <GlobalPlaylistManager />
                <ChapterDownloadsDrawer />
                <PlaybackPlayPill />
                <MediaPreviewModal />
                <PlaybackManagerProgressTracking />
                <ManualProgressTracking />
                <IssueReport />
                <ErrorExplainer />
                <SeaCommand />
                <PluginManager />
                {(__isElectronDesktop__) && (
                    serverStatus?.settings?.mediaPlayer?.mpvPrismEnabled ? (
                        <MpvCoreLazyWrapper />
                    ) : (
                        <NativePlayerLazyWrapper />
                    )
                )}
                <NakamaManager />
                <NakamaWatchPartyChatProvider />
                <NakamaWatchPartyChat />
                <Announcements />
                <LibraryExplorerDrawer />
                <PluginWebviewSlot slot="fixed" />
            </React.Suspense>

            <AppSidebarProvider>
                <AppLayout withSidebar sidebarSize="slim">
                    <AppLayoutSidebar>
                        <MainSidebar />
                    </AppLayoutSidebar>
                    <AppLayout>
                        <AppLayoutContent>
                            {children}
                        </AppLayoutContent>
                    </AppLayout>
                </AppLayout>
            </AppSidebarProvider>
        </>
    )
}

function Loader() {
    /**
     * Data loaders
     */
    useAnimeLibraryCollectionLoader()
    useAnimeCollectionLoader()
    useMangaCollectionLoader()
    useMissingEpisodesLoader()

    /**
     * Websocket listeners
     */
    useAutoDownloaderItemListener()
    useAnimeCollectionListener()
    useMiscEventListeners()
    useExtensionListener()
    useMangaListener()
    useExternalPlayerLinkListener()
    useSyncListener()
    useInvalidateQueriesListener()
    useTorrentStreamListener()
    useChangelogTourListener()
    useAuthEventListeners()

    const serverStatus = useServerStatus()

    if (serverStatus?.isOffline) {
        return <LoadingOverlayWithLogo />
    }

    return null
}

function OfflineRouteGuard() {
    const serverStatus = useServerStatus()
    const router = useRouter()
    const pathname = usePathname()

    React.useEffect(() => {
        if (!serverStatus?.isOffline && pathname.startsWith("/offline")) {
            router.push("/")
        }
    }, [serverStatus?.isOffline, pathname, router])

    return null
}
