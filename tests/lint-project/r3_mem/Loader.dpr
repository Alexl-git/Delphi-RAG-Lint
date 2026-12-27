program Loader;

{$APPTYPE CONSOLE}

type
  TEntry = record
    Name: string;
  end;
  TEntries = array[0..9] of TEntry;
  PEntries = ^TEntries;

var
  Entries, Others: PEntries;

begin
  Entries:= AllocMem(SizeOf(TEntries));
  Others:= AllocMem(SizeOf(TEntries));
  Entries[0].Name:= ParamStr(1);
  Others[0].Name:= ParamStr(2);
  Writeln(Entries[0].Name, Others[0].Name);
  Finalize(Entries[0], 10);
  FreeMem(Entries); // OK managed-type-raw-memory
  FreeMem(Others); // HIT managed-type-raw-memory
end.