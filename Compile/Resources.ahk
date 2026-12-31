; Changing the resources of the output file.

ResourceId(id, hash := true) { ; "#5" or "5" -> 5, other names stay names.
	if hash && id is String && id ~= "^#\d+$"
		id := SubStr(id, 2)
	return IsInteger(id) && id >= 0 && id <= 0xFFFF ? Integer(id) : id
}
Utf8(text) { ; Without a terminator
	b := Buffer(StrPut(text, "UTF-8")), StrPut(text, b, "UTF-8"), b.Size -= 1
	return b
}

class Resources {
	__New(file, readOnly := false) {
		this.File := file, this.LastIcon := 0, this.LastGroup := 0, this.Groups := Map(), this.h := 0
		if readOnly
			return
		if !this.h := DllCall("BeginUpdateResourceW", "str", file, "int", 0, "ptr")
			throw CompileError("The output file cannot be opened.", 0x31, file)
	}
	__Delete() => this.Close(true)
	Close(discard := false) {
		if !this.h
			return true
		h := this.h, this.h := 0
		loop { ; A virus scanner may be reading the file.
			if DllCall("EndUpdateResourceW", "ptr", h, "int", discard) || discard
				return true
			error := A_LastError
			if A_Index = 20 || error = 6
				return false
			Sleep(100)
		}
	}
	Update(type, name, language, ptr, size) => DllCall("UpdateResourceW", "ptr", this.h, type is Integer ? "ptr" : "str", type
		, name is Integer ? "ptr" : "str", name, "ushort", language, "ptr", ptr, "uint", size)
	Set(type, name, language, data, what := "") {
		if !this.Update(type, name, language, data.Ptr, data.Size)
			throw CompileError("The resource cannot be added.", type = 24 ? 0x67 : 0x46, what = "" ? this.File : what)
	}
	Delete(type, name, language) => this.Update(type, name, language, 0, 0)

	; Calls fn(module) with the file as it was before the changes.
	Read(fn) {
		if !module := DllCall("LoadLibraryExW", "str", this.File, "ptr", 0, "uint", 2, "ptr")
			throw CompileError("The output file cannot be opened.", 0x31, this.File)
		try return fn(module)
		finally DllCall("FreeLibrary", "ptr", module)
	}
	static Data(module, type, name) {
		if !r := DllCall("FindResourceW", "ptr", module, name is Integer ? "ptr" : "str", name, "ptr", type, "ptr")
			return 0
		return DllCall("LockResource", "ptr", DllCall("LoadResource", "ptr", module, "ptr", r, "ptr"), "ptr")
	}
	Languages(type, name) {
		list := []
		callback := CallbackCreate((module, type, name, language, param) => (list.Push(language & 0xFFFF), 1), , 5)
		this.Read(module => DllCall("EnumResourceLanguagesW", "ptr", module, type is Integer ? "ptr" : "str", type, name is Integer ? "ptr" : "str", name, "ptr", callback, "ptr", 0))
		CallbackFree(callback)
		return list
	}
	Names(type) { ; Names which are numbers are left out.
		list := []
		callback := CallbackCreate((module, type, name, param) => (name >= 0x10000 && list.Push(StrGet(name)), 1), , 4)
		this.Read(module => DllCall("EnumResourceNamesW", "ptr", module, type is Integer ? "ptr" : "str", type, "ptr", callback, "ptr", 0))
		CallbackFree(callback)
		return list
	}
	Size(type, name) => this.Read(module => (r := DllCall("FindResourceW", "ptr", module, name is Integer ? "ptr" : "str", name, type is Integer ? "ptr" : "str", type, "ptr"))
		? DllCall("SizeofResource", "ptr", module, "ptr", r, "uint") : 0)
	Text(type, name) => this.Read(module => ResourceText(module, type, name)) ; UTF-8
	Remove(type, name) {
		for language in this.Languages(type, name)
			this.Delete(type, name, language)
	}
	Highest(type) {
		highest := 0
		callback := CallbackCreate((module, type, name, param) => (name < 0x10000 && name > highest ? highest := name : 0, 1), , 4)
		this.Read(module => DllCall("EnumResourceNamesW", "ptr", module, "ptr", type, "ptr", callback, "ptr", 0))
		CallbackFree(callback)
		return highest
	}

	; Adds or replaces an icon group.  id 0: the next free one.  Returns false if the file isn't an icon.
	SetIcon(file, id) {
		if file is Buffer
			ico := file
		else
			try ico := FileRead(file, "RAW")
			catch
				return false
		if ico.Size < 6 || NumGet(ico, "uint") != 0x10000 || (count := NumGet(ico, 4, "ushort")) * 16 + 6 > ico.Size
			return false
		this.LastIcon := this.LastIcon || this.Highest(3)
		if !id
			id := this.LastGroup := (this.LastGroup || this.Highest(14)) + 1
		; Icons are overwritten, not deleted first: Windows doesn't accept an icon again which was added and deleted.
		old := this.Groups.Has(id) ? this.Groups[id] : this.Read(module => IconsOfGroup(Resources.Data(module, 14, id)))
		used := this.Groups[id] := []
		group := Buffer(6 + count * 14)
		DllCall("RtlMoveMemory", "ptr", group, "ptr", ico, "uptr", 6)
		loop count {
			from := ico.Ptr + 6 + (A_Index - 1) * 16, to := group.Ptr + 6 + (A_Index - 1) * 14
			icon := A_Index <= old.Length ? old[A_Index] : ++this.LastIcon
			size := NumGet(from, 8, "uint"), offset := NumGet(from, 12, "uint")
			if offset + size > ico.Size
				return false
			DllCall("RtlMoveMemory", "ptr", to, "ptr", from, "uptr", 12), NumPut("ushort", icon, to, 12), used.Push(icon)
			if !this.Update(3, icon, 0x409, ico.Ptr + offset, size)
				return false
		}
		loop old.Length - count
			this.Delete(3, old[count + A_Index], 0x409)
		return this.Update(14, id, 0x409, group.Ptr, group.Size)
	}

	; info: Map of names to texts; an empty text removes the entry.
	SetVersionInfo(info) {
		root := this.Read(module => (p := Resources.Data(module, 16, 1)) ? VersionNode(p) : "")
		if !root
			throw CompileError("The version information cannot be read.", 0x31, this.File)
		language := 0x409, tables := root.Child("StringFileInfo"), texts := tables.Child(tables.Children.Length ? tables.Children[1].Name : "040904b0")
		for name, text in info {
			if name = "Language" {
				if !IsInteger(text)
					throw CompileError("The language must be a number.", 0x67, text)
				language := Integer(text)
				continue
			}
			if text = "" || IsNumber(text) && !text ; 0 also removes it, as with Ahk2Exe.
				texts.Remove(name)
			else
				texts.Child(name).SetText(text)
			if name = "FileVersion" || name = "ProductVersion" {
				v := VersionNumber(text), offset := name = "FileVersion" ? 8 : 16
				NumPut("uint", v >> 32 & 0xFFFFFFFF, "uint", v & 0xFFFFFFFF, root.Data, offset)
			}
		}
		if texts.Name != (table := Format("{:04x}", language) "04b0") {
			texts.Name := language = 0x409 ? table : Format("{:04X}", language) "04b0"
			if translation := root.Child("VarFileInfo").Child("Translation")
				NumPut("ushort", language, translation.Data)
		}
		this.Set(16, 1, language, root.Save())
		for other in this.Languages(16, 1) ; Deleting a language which doesn't exist would make all later changes fail.
			if other != language
				this.Delete(16, 1, other)
	}
}

ResourceText(module, type, name) {
	if !r := DllCall("FindResourceW", "ptr", module, "str", name, type is Integer ? "ptr" : "str", type, "ptr")
		return ""
	return StrGet(DllCall("LockResource", "ptr", DllCall("LoadResource", "ptr", module, "ptr", r, "ptr"), "ptr"), DllCall("SizeofResource", "ptr", module, "ptr", r, "uint"), "UTF-8")
}
IconsOfGroup(p) {
	ids := []
	if p
		loop NumGet(p, 4, "ushort")
			ids.Push(NumGet(p, 6 + (A_Index - 1) * 14 + 12, "ushort"))
	return ids
}
VersionNumber(text) { ; "1.2.3.4" -> 64-bit number
	r := 0
	loop 4 {
		if !RegExMatch(text, "^(\d+).?", &m)
			break
		text := SubStr(text, m.Len + 1), r |= (m[1] & 0xFFFF) << (4 - A_Index) * 16
	}
	return r
}

; A node of a VS_VERSIONINFO resource.
class VersionNode {
	__New(p := 0) {
		this.Name := "", this.Data := Buffer(0), this.IsText := 1, this.Length := 0, this.Children := []
		if !p
			return
		end := p + NumGet(p, "ushort"), this.Length := NumGet(p, 2, "ushort"), this.IsText := NumGet(p, 4, "ushort")
		this.Name := StrGet(p + 6), p := Align(p + 6 + StrLen(this.Name) * 2 + 2, 4)
		size := this.Length * (this.IsText ? 2 : 1), this.Data := Buffer(size)
		DllCall("RtlMoveMemory", "ptr", this.Data, "ptr", p, "uptr", size), p := Align(p + size, 4)
		while p < end
			this.Children.Push(VersionNode(p)), p := Align(p + NumGet(p, "ushort"), 4)
	}
	Child(name) {
		for c in this.Children
			if c.Name = name
				return c
		c := VersionNode(), c.Name := name, this.Children.Push(c)
		return c
	}
	Remove(name) {
		for i, c in this.Children
			if c.Name = name
				return this.Children.RemoveAt(i)
	}
	SetText(text) {
		this.Data := Buffer(StrPut(text, "UTF-16")), StrPut(text, this.Data, "UTF-16")
		this.IsText := 1, this.Length := StrLen(text) + 1
	}
	Save() {
		parts := [], size := Align(6 + StrLen(this.Name) * 2 + 2, 4) + this.Data.Size, offsets := []
		for c in this.Children
			part := c.Save(), size := Align(size, 4), offsets.Push(size), parts.Push(part), size += part.Size
		b := Buffer(size, 0)
		NumPut("ushort", size, "ushort", this.Length, "ushort", this.IsText, b), StrPut(this.Name, b.Ptr + 6, "UTF-16")
		DllCall("RtlMoveMemory", "ptr", b.Ptr + Align(6 + StrLen(this.Name) * 2 + 2, 4), "ptr", this.Data, "uptr", this.Data.Size)
		for i, part in parts
			DllCall("RtlMoveMemory", "ptr", b.Ptr + offsets[i], "ptr", part, "uptr", part.Size)
		return b
	}
}

SetSubsystem(file, subsystem) { ; 3 = console.  The offset is the same for 32 and 64 bit.
	f := FileOpen(file, "rw", "UTF-8-RAW"), f.Pos := 60, f.Pos := f.ReadUInt() + 92, f.WriteUShort(subsystem), f.Close()
}
