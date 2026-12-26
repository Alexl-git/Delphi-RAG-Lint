unit DRagLint.Report.AuthorNames;

{ drag-lint 2.9 -- lane KNOWMAP29: the names of the people in a commit history, for a report that shows them. One place for three
  rules: a .mailmap file joins the spellings of one person; two commits with the same name (case ignored) are of the same person;
  a report can show letters (A1, A2, ...) instead of names. Addresses are used for the .mailmap and for one count, and are never handed out. }

interface

uses
  System.Generics.Collections;

type
  /// <summary>The entries of one .mailmap file (the format of git; used for hg too).</summary>
  /// <remarks>Read-only after Create. Not thread-safe.</remarks>
  TMailmap = class
  strict private
    FEntries: TDictionary<string, TArray<string>>;
    procedure AddLine(const pLine: string);
  public
    /// <summary>Reads the entries.</summary>
    /// <param name="pText">The text of the file; '' = no entry. A line that has not the format is skipped, as git does.</param>
    constructor Create(const pText: string);
    destructor Destroy; override;
    /// <summary>Replaces name and address by the proper ones.</summary>
    /// <param name="pName">The name as committed.</param>
    /// <param name="pMail">The address as committed.</param>
    /// <remarks>An entry for name and address wins over one for the address alone. Case is ignored.</remarks>
    procedure Map(var pName, pMail: string);
  end;

  /// <summary>The people of a history, each once.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TAuthorNames = class
  strict private
    FNames: TList<string>;
    FByName: TDictionary<string, Integer>;
    FByMail: TDictionary<string, Integer>;
    FShared: TDictionary<string, Boolean>;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>The number of the person who made a commit; a new one is added.</summary>
    /// <param name="pName">The name, already mapped; '' = the part of the address before the @, else 'unknown'.</param>
    /// <param name="pMail">The address, already mapped; '' when there is none.</param>
    /// <returns>A position from 0. The spelling met first is kept.</returns>
    function Add(const pName, pMail: string): Integer;
    /// <summary>Finds a person by name.</summary>
    /// <param name="pName">The name, any case.</param>
    /// <returns>The position, or -1.</returns>
    function Find(const pName: string): Integer;
    /// <summary>The names by position.</summary>
    /// <returns>A copy.</returns>
    function Names: TArray<string>;
    /// <summary>How many addresses were used under more than one name: a hint that a .mailmap is missing.</summary>
    /// <returns>The number of addresses.</returns>
    function SharedAddresses: Integer;
  end;

/// <summary>The letters that stand for a person.</summary>
/// <param name="pPlace">The place, from 0.</param>
/// <returns>'A1' for 0, 'A2' for 1.</returns>
function AuthorLetter(pPlace: Integer): string;

implementation

uses
  System.SysUtils;

const
  NOT_FOUND = -1;
  UNKNOWN_NAME = 'unknown';
  KEY_GAP = #0;

function AuthorLetter(pPlace: Integer): string;
begin
  Result:= 'A' + IntToStr(pPlace + 1);
end;

{ TMailmap }

constructor TMailmap.Create(const pText: string);
begin
  inherited Create;
  FEntries:= TDictionary<string, TArray<string>>.Create;
  for var Line in pText.Split([#10]) do
    AddLine(Line.Trim);
end;

destructor TMailmap.Destroy;
begin
  FEntries.Free;
  inherited;
end;

{ 'Proper Name <proper@mail> Commit Name <commit@mail>': the last address is the one committed, everything before it but one address is
  optional. }
procedure TMailmap.AddLine(const pLine: string);
begin
  if (pLine = '') or pLine.StartsWith('#') then
    Exit;
  var Names, Mails: TArray<string>;
  var Rest:= pLine;
  while (Length(Mails) < 2) and Rest.Contains('<') and Rest.Contains('>') do
  begin
    var Open:= Rest.IndexOf('<');
    var Close:= Rest.IndexOf('>', Open);
    if Close < 0 then
      Exit;
    Names:= Names + [Rest.Substring(0, Open).Trim];
    Mails:= Mails + [Rest.Substring(Open + 1, Close - Open - 1).Trim];
    Rest:= Rest.Substring(Close + 1);
  end;
  if Length(Mails) = 0 then
    Exit;
  if Length(Mails) = 1 then
    FEntries.AddOrSetValue(KEY_GAP + Mails[0].ToLower, [Names[0], ''])
  else
    FEntries.AddOrSetValue(Names[1].ToLower + KEY_GAP + Mails[1].ToLower, [Names[0], Mails[0]]);
end;

procedure TMailmap.Map(var pName, pMail: string);
begin
  var Proper: TArray<string>;
  if not FEntries.TryGetValue(pName.ToLower + KEY_GAP + pMail.ToLower, Proper) and not FEntries.TryGetValue(KEY_GAP + pMail.ToLower, Proper) then
    Exit;
  if Proper[0] <> '' then
    pName:= Proper[0];
  if Proper[1] <> '' then
    pMail:= Proper[1];
end;

{ TAuthorNames }

constructor TAuthorNames.Create;
begin
  inherited;
  FNames:= TList<string>.Create;
  FByName:= TDictionary<string, Integer>.Create;
  FByMail:= TDictionary<string, Integer>.Create;
  FShared:= TDictionary<string, Boolean>.Create;
end;

destructor TAuthorNames.Destroy;
begin
  FShared.Free;
  FByMail.Free;
  FByName.Free;
  FNames.Free;
  inherited;
end;

function TAuthorNames.Add(const pName, pMail: string): Integer;
begin
  var Shown:= pName.Trim;
  if Shown = '' then
    Shown:= (pMail + '@').Split(['@'])[0].Trim;
  if Shown = '' then
    Shown:= UNKNOWN_NAME;
  if not FByName.TryGetValue(Shown.ToLower, Result) then
  begin
    Result:= FNames.Add(Shown);
    FByName.Add(Shown.ToLower, Result);
  end;
  if pMail = '' then
    Exit;
  var Before: Integer;
  if not FByMail.TryGetValue(pMail.ToLower, Before) then
    FByMail.Add(pMail.ToLower, Result)
  else if Before <> Result then
    FShared.AddOrSetValue(pMail.ToLower, True);
end;

function TAuthorNames.Find(const pName: string): Integer;
begin
  if not FByName.TryGetValue(pName.Trim.ToLower, Result) then
    Result:= NOT_FOUND;
end;

function TAuthorNames.Names: TArray<string>;
begin
  Result:= FNames.ToArray;
end;

function TAuthorNames.SharedAddresses: Integer;
begin
  Result:= FShared.Count;
end;

end.
