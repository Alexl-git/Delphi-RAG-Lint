unit DRagLint.Lint.GeneratedCode;

// v162 ORMGEN5.2 D4 (owner ruling 2026-12-01): code the ORM generator writes (gen-orm / gen-dataservice /
// update-orm) is long and branchy by construction -- the size and complexity rules measured 141 findings on 592
// generated units that nobody can act on. A unit carrying the generator's DB-RAD region marker is exempt from
// exactly the size / complexity rules below; every other rule still runs. ONE helper, used at the one place the
// findings are filtered (FinalizeAndOutput).
interface

/// <summary>True for the size / complexity rules that skip generator-marked units: cyclomatic-complexity,
/// cognitive-complexity, god-class, duplicate-code, unit-too-large, method-too-long.</summary>
/// <param name="pRuleId">Rule id of a finding.</param>
/// <returns>True when a finding of the rule is dropped for a unit carrying the generator marker.</returns>
function IsGeneratedSizeRule(const pRuleId: string): Boolean;

/// <summary>True when the text holds the generator header marker: a DB-RAD region start line
/// (REGION 'DB-RAD &lt;id&gt; hash=&lt;16 hex&gt;' in a compiler-directive brace), which gen-orm / gen-dataservice / update-orm write and keep.</summary>
/// <param name="pText">Source text (any prefix of the unit that reaches the first region is enough).</param>
/// <returns>True when the marker is present.</returns>
function HasGeneratorMarker(const pText: string): Boolean;

/// <summary>True when the file carries the generator marker (reads the first 32 KB, once per path per run).</summary>
/// <param name="pFileName">Unit path; a missing or unreadable file is not marked.</param>
/// <returns>True when HasGeneratorMarker holds for the file's head.</returns>
/// <remarks>Not thread-safe; called from the single-threaded finding filter.</remarks>
function IsGeneratorMarkedFile(const pFileName: string): Boolean;

/// <summary>True when a finding must be dropped: its rule is a size / complexity rule and its file is marked.</summary>
/// <param name="pRuleId">Rule id of the finding.</param>
/// <param name="pFileName">File the finding is reported in.</param>
/// <returns>True = drop the finding.</returns>
function DropForGeneratedCode(const pRuleId, pFileName: string): Boolean;

implementation

uses
  System.SysUtils, System.Classes, System.StrUtils, System.Generics.Collections;

const
  SIZE_RULES: array[0..5] of string = ('cyclomatic-complexity', 'cognitive-complexity', 'god-class', 'duplicate-code',
    'unit-too-large', 'method-too-long');
  REGION_MARK = '{$REGION ''DB-RAD ';
  HASH_MARK = ' hash=';
  HEAD_BYTES = 32768;
  HASH_WINDOW = 40;

var
  GMarked: TDictionary<string, Boolean>;

function IsGeneratedSizeRule(const pRuleId: string): Boolean;
begin
  Result:= MatchText(pRuleId, SIZE_RULES);
end;

function HasGeneratorMarker(const pText: string): Boolean;
var
  P: Integer;
begin
  P:= Pos(REGION_MARK, pText);
  while P > 0 do
  begin
    // the start line also names a hash; the end-region line has none
    if Copy(pText, P, HASH_WINDOW).Contains(HASH_MARK) then
      Exit(True);
    P:= PosEx(REGION_MARK, pText, P + 1);
  end;
  Result:= False;
end;

function IsGeneratorMarkedFile(const pFileName: string): Boolean;
var
  Stream: TFileStream;
  Buf: TBytes;
  N: Integer;
begin
  if GMarked.TryGetValue(pFileName, Result) then
    Exit;
  Result:= False;
  if FileExists(pFileName) then
  try
    Stream:= TFileStream.Create(pFileName, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Buf, HEAD_BYTES);
      N:= Stream.Read(Buf[0], HEAD_BYTES);
      Result:= HasGeneratorMarker(TEncoding.ANSI.GetString(Buf, 0, N));
    finally
      Stream.Free;
    end;
  except
    on Exception do
      Result:= False;
  end;
  GMarked.Add(pFileName, Result);
end;

function DropForGeneratedCode(const pRuleId, pFileName: string): Boolean;
begin
  Result:= IsGeneratedSizeRule(pRuleId) and (pFileName <> '') and IsGeneratorMarkedFile(pFileName);
end;

initialization
  GMarked:= TDictionary<string, Boolean>.Create;

finalization
  GMarked.Free;

end.