unit DRagLint.FormsMap.Spelling;

/// <summary>2.8 SIBLING28: Pascal names are not case-sensitive, refs.name_text keeps the spelling of the place. This unit lists
/// the spellings under which a project mentions its forms, so that a query by name keeps the index of refs.name_text.</summary>

interface

uses
  System.Generics.Collections
  , DRagLint.Storage.SQLite
  ;

type
  /// <summary>The spellings of a fixed set of names in the refs of one or more indexes.</summary>
  /// <remarks>Each index is read once, in Create. Not thread-safe; owned by the caller.</remarks>
  TNameSpellings = class
  strict private
    FLists: TDictionary<string, string>;
    class function KeyOf(AStore: TSQLiteSymbolStore; const AName: string): string; static;
  public
    /// <summary>Reads the spellings of ANames from every store.</summary>
    /// <param name="AStores">Open stores; a nil entry is skipped.</param>
    /// <param name="ANames">The names, in any case.</param>
    constructor Create(const AStores: TArray<TSQLiteSymbolStore>; const ANames: TArray<string>);
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>The spellings of AName as the inside of an SQL IN (...) list.</summary>
    /// <param name="AStore">One of the stores given to Create.</param>
    /// <param name="AName">The name; case-insensitive.</param>
    /// <returns>Quoted literals, comma-separated; AName itself is always among them.</returns>
    function InList(AStore: TSQLiteSymbolStore; const AName: string): string;
  end;

implementation

uses
  System.SysUtils
  , FireDAC.Comp.Client
  ;

class function TNameSpellings.KeyOf(AStore: TSQLiteSymbolStore; const AName: string): string;
begin
  Result:= IntToHex(NativeInt(AStore)) + ':' + LowerCase(AName);
end;

constructor TNameSpellings.Create(const AStores: TArray<TSQLiteSymbolStore>; const ANames: TArray<string>);
begin
  inherited Create;
  FLists:= TDictionary<string, string>.Create;
  var Quoted: TArray<string>:= [];
  for var Name: string in ANames do
    if Name <> '' then Quoted:= Quoted + [QuotedStr(LowerCase(Name))];
  if Length(Quoted) = 0 then Exit;
  var Wanted: string:= string.Join(',', Quoted);
  var Q: TFDQuery:= TFDQuery.Create(nil);
  try
    for var Store: TSQLiteSymbolStore in AStores do
    begin
      if Store = nil then Continue;
      Q.Close;
      Q.Connection:= Store.GetConnection;
      Q.Open('SELECT DISTINCT name_text FROM refs WHERE lower(name_text) IN (' + Wanted + ') ORDER BY name_text');  // dl:ok sql-injection-concat@37cf -- REVIEWED 2026-12-25 (SIBLING28): every value goes through QuotedStr; read-only query
      while not Q.Eof do
      begin
        var Spelling: string:= Q.Fields[0].AsString;
        var Known: string;
        if not FLists.TryGetValue(KeyOf(Store, Spelling), Known) then Known:= '';
        FLists.AddOrSetValue(KeyOf(Store, Spelling), Known + ',' + QuotedStr(Spelling));
        Q.Next;
      end;
    end;
  finally
    Q.Free;
  end;
end;

destructor TNameSpellings.Destroy;
begin
  FLists.Free;
  inherited Destroy;
end;

function TNameSpellings.InList(AStore: TSQLiteSymbolStore; const AName: string): string;
var
  Known: string;
begin
  if not FLists.TryGetValue(KeyOf(AStore, AName), Known) then Known:= '';
  Result:= QuotedStr(AName) + Known;
end;

end.
