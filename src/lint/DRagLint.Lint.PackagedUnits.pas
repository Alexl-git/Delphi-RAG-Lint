unit DRagLint.Lint.PackagedUnits;

/// <summary>Which units of an index a package (.dpk) publishes. What such a unit declares in its interface is for other
/// programs, so "nothing in this index uses it" says nothing about it.</summary>

interface

uses
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces;

type
  /// <summary>The units that stand in the `contains` clause of an indexed package.</summary>
  /// <remarks>Read once, at the first question. Not thread-safe. The store must outlive the object.</remarks>
  TPackagedUnits = class
  strict private
    FStore: ISymbolStore;
    FNames: TDictionary<string, Boolean>;
    procedure Load;
  public
    /// <summary>Remembers the index; nothing is read yet.</summary>
    /// <param name="AStore">The project index; nil answers False to every question.</param>
    constructor Create(const AStore: ISymbolStore);
    destructor Destroy; override;
    /// <summary>Whether a package of the index contains the unit.</summary>
    /// <param name="AUnitPath">File of the unit.</param>
    /// <returns>True when an indexed .dpk names a unit with the name of this file.</returns>
    function Contains(const AUnitPath: string): Boolean;
  end;

implementation

uses
  System.SysUtils;

constructor TPackagedUnits.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
end;

destructor TPackagedUnits.Destroy;
begin
  FNames.Free;
  inherited;
end;

procedure TPackagedUnits.Load;
begin
  FNames:= TDictionary<string, Boolean>.Create;
  if FStore = nil then Exit;
  for var FileId: Int64 in FStore.GetAllFileIds do
    if SameText(ExtractFileExt(FStore.GetFilePath(FileId)), '.dpk') then
      for var U: TUnitUse in FStore.GetUnitUsesForFile(FileId) do FNames.AddOrSetValue(LowerCase(U.UnitName), True);
end;

function TPackagedUnits.Contains(const AUnitPath: string): Boolean;
begin
  if FNames = nil then Load;
  Result:= FNames.ContainsKey(LowerCase(ChangeFileExt(ExtractFileName(AUnitPath), '')));
end;

end.