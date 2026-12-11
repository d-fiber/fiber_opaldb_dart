## 1.0.0

* Adds `@OpalDB`, which declares a tree of files and folders kept in per-writer journals, and the builder that generates its code with `dart run build_runner build`.
* Adds the fields a model holds its values in: `StringOdb`, `IntOdb`, `ObjectOdb`, `ListOdb`, `MapOdb`, `AssetOdb` and the others, written as elements, as attributes with `.attribute()` or sealed with `.sealed()`.
* Adds the evolution of models: `.renamedFrom(...)`, `.named(...)`, `.entriesNamed(...)`, `OdbNames` and `OdbEnumNames` keep data written under earlier names readable, a required field reads its default from older data, and `OdbMigration` changes the data of a tree once, at a version older programs no longer write.
* Adds `exportXml`, which writes a tree, a folder or a file as XML, and `odbEntityMapping`, with which every XML opaldb writes escapes a carriage return of a text as `&#xD;`, so that it reads back the same with every version of `package:xml`.
* Adds the merge of the changes of several writers, the folder shared through git: each clone writes journals of its own, a tree follows what git does to its folder while it is open, two clones creating the same file keep what both wrote, and `dart run opaldb:repair` resolves the conflict of a folder copied with its local state.
* Adds `close`, which saves what waits, then ends every stream of a tree and lets go of the watch of its journals and of what it read; a tree used after it closed throws an `OdbClosedError`.
* Adds the assets of a tree, named by their SHA-256 and stored with their previews and compressed forms.
* Ships the native engine prebuilt for macOS, Linux and Windows on arm64 and x64, checked by SHA-256, so that a project needs neither Rust nor a C compiler; its store writes the same epochs, locks and git files as the Dart one, reads a tree again after git takes a journal back, and makes the same anchored creations.
