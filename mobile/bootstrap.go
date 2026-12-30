package mobile

import (
	"os"
	"path/filepath"
	"seanime/internal/core"
	"seanime/internal/database/models"
	"sync"
	"time"
)

const bootstrapMarkerFile = ".aniwatch-ios-bootstrap-v1"

// StarterExtensionManifests lists curated, verified online streaming, torrent,
// and manga providers installed automatically on first launch so Aniwatch iOS
// works out of the box without manual setup.
var StarterExtensionManifests = []string{
	// Verified online streaming providers (sub + dub)
	"https://raw.githubusercontent.com/Pal-droid/Seanime-Providers/main/src/anime/animeheaven/manifest.json",
	"https://raw.githubusercontent.com/Thekingcrusher/online-stream-providers/refs/heads/main/kaa/manifest.json",
	"https://raw.githubusercontent.com/Pal-droid/Seanime-Providers/main/src/anime/animegg/manifest.json",
	// Anime torrent provider
	"https://raw.githubusercontent.com/faddix/seanime-animetosho-new/main/animetosho-new.json",
	// Manga provider
	"https://raw.githubusercontent.com/Pal-droid/Seanime-Providers/main/src/manga/mangafire/manifest.json",
}

var (
	activeAppMu sync.RWMutex
	activeApp   *core.App
)

func setActiveApp(app *core.App) {
	activeAppMu.Lock()
	activeApp = app
	activeAppMu.Unlock()
}

func getActiveApp() *core.App {
	activeAppMu.RLock()
	defer activeAppMu.RUnlock()
	return activeApp
}

// bootstrapMobileDefaults ensures first-run mobile installs have sensible
// standalone settings (online streaming, manga, torrent streaming, watch
// continuity) so the app is ready to use immediately without a setup wizard.
func bootstrapMobileDefaults(app *core.App, dataDir string) {
	if app == nil || app.Database == nil {
		return
	}

	existing, err := app.Database.GetSettings()
	if err != nil || existing == nil || existing.Library == nil {
		settings := &models.Settings{
			BaseModel: models.BaseModel{
				ID:        1,
				UpdatedAt: time.Now(),
			},
			Library: &models.LibrarySettings{
				LibraryPath:                     "",
				LibraryPaths:                    []string{},
				AutoUpdateProgress:              true,
				TorrentProvider:                 "animetosho-new",
				AutoSelectTorrentProvider:       "animetosho-new",
				EnableOnlinestream:              true,
				IncludeOnlineStreamingInLibrary: true,
				EnableWatchContinuity:           true,
				EnableManga:                     true,
				DisableUpdateCheck:              false,
			},
			MediaPlayer: &models.MediaPlayerSettings{},
			Torrent:     &models.TorrentSettings{},
			Anilist: &models.AnilistSettings{
				HideAudienceScore:  false,
				EnableAdultContent: true,
			},
			Discord:       &models.DiscordSettings{},
			Manga:         &models.MangaSettings{},
			Notifications: &models.NotificationSettings{},
			Nakama:        &models.NakamaSettings{},
			AutoDownloader: &models.AutoDownloaderSettings{
				Provider:              "animetosho-new",
				Interval:              20,
				Enabled:               false,
				DownloadAutomatically: true,
				EnableEnhancedQueries: true,
			},
		}

		if saved, upsertErr := app.Database.UpsertSettings(settings); upsertErr == nil && saved != nil {
			app.InitOrRefreshModules()
		}
	}

	// Install starter providers once in the background after initial page load
	// so startup and /api/v1/status stay instant and uncontended.
	markerPath := filepath.Join(dataDir, bootstrapMarkerFile)
	if _, statErr := os.Stat(markerPath); os.IsNotExist(statErr) {
		go func() {
			time.Sleep(4 * time.Second)
			installed := installStarterExtensions(app)
			if installed > 0 {
				_ = os.WriteFile(markerPath, []byte(time.Now().UTC().Format(time.RFC3339)+"\n"), 0600)
			}
		}()
	}
}

func installStarterExtensions(app *core.App) int {
	if app == nil || app.ExtensionRepository == nil {
		return 0
	}
	installed := 0
	for _, uri := range StarterExtensionManifests {
		if _, err := app.ExtensionRepository.InstallExternalExtension(uri); err == nil {
			installed++
		}
	}
	return installed
}

// InstallStarterProviders installs or refreshes the curated starter streaming,
// torrent, and manga providers. Exported via gomobile for the iOS Diagnostics sheet.
func InstallStarterProviders() int {
	app := getActiveApp()
	if app == nil {
		return 0
	}
	return installStarterExtensions(app)
}
