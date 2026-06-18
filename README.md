# WiiU-Shop 

Download and extract back-ups of your [Wii U](https://www.nintendo.com/en-gb/Wii-U/Wii-U-344102.html) eShop purchases directly from the eShop CDN. 

## Usage 

```
wiiu-shop -h
OVERVIEW: Task Descriptions

dl: download title from eShop CDN
ex: extract title from .app/.h3 files
it: download and extract (install) title, with one combined task
tm: show overview of title meta data
de: decrypt title key and file system tree
tk: generate title ticket
cr: generate title certificates
rm: remove previously downloaded files

USAGE: wiiu-shop <task> [<destination>] [<title>]

ARGUMENTS:
  <task>                  Task to execute: dl, ex, it, tm, de, tk, cr, rm
  <destination>           Destination file path (defaults to ~/Downloads)
  <title>                 Title ID of eShop item (required for dl task)

OPTIONS:
  -h, --help              Show help information.
```

## Install 

### Mint
```
mint run bgrojr/WiiU-Shop wiiu-shop <task> <destination> <title>
```

### From Source 
```
git clone https://github.com/bgrojr/WiiU-Shop
cd WiiU-Shop
swift build -c release
cp .build/release/wiiu-shop /usr/local/bin/ 
```

> [!CAUTION]
> This software is intended for legal use and is not affiliated with or endorsed by Nintendo.
> Downloading and using copyrighted material without proper authorization is prohibited.
> Please make sure to follow all legal and ethical guidelines before using this software.

## License 

This program is distributed under the MIT License. For more information, see the [LICENSE](LICENSE) file. 

## Acknowledgements 

Command-line argument parsing uses Apple's [Argument Parser](https://apple.github.io/swift-argument-parser/) package: 
- [apple/swift-argument-parser](https://github.com/apple/swift-argument-parser)

Logging uses Apple's [Logging](https://apple.github.io/swift-log/) package: 
- [apple/swift-log](https://github.com/apple/swift-log)

Cryptographic routines come from the excellent [CryptoSwift](https://cryptoswift.io) package: 
- [krzyzanowskim/CryptoSwift](https://github.com/krzyzanowskim/CryptoSwift): comprehensive collection of cryptographic algorithms implemented in pure Swift code 

Information about the file formats used by the eShop CDN and the procedures used to work with those files comes from several very helpful sources in the WiiU homebrew community: 
- [ihaveamac/wiiu-things](https://github.com/ihaveamac/wiiu-things): documentation of the filesystem table (FST) format 
- [ajd4096/nuspy](https://github.com/ajd4096/nuspy): useful information on parsing title meta data
- [VitaSmith/cdecrypt](https://github.com/VitaSmith/cdecrypt): information on CDN file types and the general approach to file decryption 
- [FIX94/wud2app](https://github.com/FIX94/wud2app): definitions of filesystem data structures 
- [Pokes303/WUPDownloader](https://github.com/Pokes303/WUPDownloader): examples of CDN content file organization and the download process 
- [Xpl0itU/WiiUDownloader](https://github.com/Xpl0itU/WiiUDownloader): example usage of non-C++ AES/CBC cryptographic routines and the hash tree extraction process 

