## 1.0.0

* Adds `@OpalDB`, which declares a tree of XML files and folders, and the builder that generates its code with `dart run build_runner build`.
* Adds the fields a model holds its values in: `StringOdb`, `IntOdb`, `ObjectOdb`, `ListOdb`, `MapOdb`, `AssetOdb` and the others, written as elements, as attributes with `.attribute()` or sealed with `.sealed()`.
* Adds the merge of the changes of several writers, kept in one journal per writer, and the relay that carries them between machines.
* Adds the assets of a tree, named by their SHA-256 and stored with their previews and compressed forms.
