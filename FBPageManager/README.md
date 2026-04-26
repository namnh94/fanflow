# FB Page Manager - macOS Application

A personal macOS application for managing and automatically writing posts to multiple Facebook fan pages.

## Features

- **Multi-Page Management**: Add and manage multiple Facebook fan pages from a single interface
- **Post Scheduling**: Create and schedule posts for future publication
- **Auto-Posting**: Automatically generate and publish posts from various content sources:
  - RSS feeds
  - Local text files
  - Custom API endpoints
- **Draft Support**: Save posts as drafts before publishing
- **Status Tracking**: Monitor post status (Draft, Scheduled, Published, Failed)

## Requirements

- macOS 13.0 or later
- Xcode 15.0 or later
- Facebook Developer Account with app credentials
- Page Access Tokens with `publish_pages` permission

## Installation

1. Open the project in Xcode:
   ```bash
   open FBPageManager/FBPageManager.xcodeproj
   ```

2. Select your development team in the project settings for code signing

3. Build and run (⌘R)

## Getting Started

### Adding a Facebook Page

1. Click the "+" button in the sidebar
2. Enter your Page Name, Page ID, and Access Token
3. Click "Add Page"

**Note**: To get your Page Access Token:
- Go to [Facebook Graph API Explorer](https://developers.facebook.com/tools/explorer/)
- Select your app and request `pages_manage_posts` and `pages_read_engagement` permissions
- Generate the token and copy it

### Creating a Post

1. Select a page from the sidebar
2. Click "New Post"
3. Write your content
4. Choose a scheduled time or save as draft
5. Click "Schedule Post"

### Setting Up Auto-Posting

1. Go to Settings → Auto Post
2. Enable "Auto Posting"
3. Select days of the week
4. Add posting times
5. Configure content sources in the "Content Sources" tab

## Project Structure

```
FBPageManager/
├── FBPageManager/
│   ├── AppDelegate.swift          # App entry point
│   ├── ContentView.swift           # Main UI views
│   ├── Models.swift                # Data models & ViewModel
│   ├── FacebookAPI.swift           # Facebook Graph API integration
│   ├── AutoPostManager.swift       # Auto-posting scheduler
│   ├── SettingsView.swift          # Settings UI
│   └── Info.plist                  # App configuration
└── FBPageManager.xcodeproj/        # Xcode project file
```

## Configuration

### Facebook API Permissions Required

- `pages_manage_posts` - Create and manage posts
- `pages_read_engagement` - Read page information
- `pages_show_list` - List pages managed by the user

### Content Sources

**RSS Feed**: Automatically create posts from RSS feed items
- Provide the RSS feed URL

**Local Folder**: Monitor a folder for text files
- Each .txt or .md file becomes a post
- Processed files are moved to `_processed` subfolder

**API Endpoint**: Fetch content from a custom JSON API
- Expected format: `{ "items": [{ "title": "...", "content": "..." }] }`

## Security Notes

- Access tokens are stored locally in UserDefaults (encrypted by macOS)
- Never commit access tokens to version control
- Consider using Keychain for enhanced security in production

## Building for Distribution

1. Archive the project (Product → Archive)
2. Export as a signed application
3. Distribute the .app bundle

## Troubleshooting

**Posts not publishing?**
- Verify your access token hasn't expired
- Check that your app has the required permissions
- Ensure the page is published and visible

**Auto-posting not working?**
- Make sure the app is running
- Check that auto-posting is enabled in settings
- Verify content sources are active and accessible

## License

This is a personal application. All rights reserved.

## Disclaimer

This application is for personal use only. Make sure to comply with Facebook's Platform Policies and Terms of Service when using this application.
