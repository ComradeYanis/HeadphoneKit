# Dependency licenses

The package declares no external SwiftPM dependencies. It links Apple system frameworks. The Sony implementation uses protocol layouts and behaviors from the following pinned references, with the original MIT notices included.

| Used reference | License |
|---|---|
| [XM6 Control fcebe59ce0d2754b3c2235935a020aaa25627021](https://github.com/ruimartins23/xm6-control/tree/fcebe59ce0d2754b3c2235935a020aaa25627021) | [MIT](licenses/xm6-control-MIT.txt), Rui Martins |
| [SonyBridge d0ecd561ebf6f1cb87ffbf29528107b2221724d5](https://github.com/AmitRajput-Dev/SonyBridge/tree/d0ecd561ebf6f1cb87ffbf29528107b2221724d5) | [MIT](licenses/sonybridge-MIT.txt), Nir Harel, Mor Gal, Sem Visscher, jimzrt, guilhermealbm, and other contributors |

Other reviewed projects are source references. Their code, artwork, and libraries are outside the package. The Open Sound Connect macOS repository, HeadBridge, and mos9527's SonyHeadphonesClient have MIT licenses at the revisions recorded in the [competitor analysis](competitor-analysis.md). Gadgetbridge's project license is AGPL v3, with the reviewed XM6 coordinator source allowing version 3 or later. The published capture details in [sony-device-center issue 74](https://github.com/marconvcm/sony-device-center/issues/74) supplied test evidence for the protocol, and the implementation does not link its code.
