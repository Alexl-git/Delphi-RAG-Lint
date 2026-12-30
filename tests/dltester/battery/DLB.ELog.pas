unit DLB.ELog;

/// <summary>The new EurekaLog entries of a battery run: a program that dies between two tests leaves a report there and nothing in the test results.</summary>
/// <remarks>Seven crashes of the tester's own clean-up process lay in DLTester1.el for two days before anybody looked (2.13).</remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>Reads the .el files once at the start of a run and names what is new at its end.</summary>
  /// <remarks>Other programs of this account write to the same folder, so an entry is information and never turns a run red.</remarks>
  TDLBELog = class
  strict private
    FRoot: string;
    FKnown: TDictionary<string, Boolean>;
    function Entries: TArray<string>;
  public
    /// <summary>Remembers the entries that are there now.</summary>
    /// <param name="pRoot">EurekaLog's "Bug Reports" folder, with one folder per program; it need not exist.</param>
    constructor Create(const pRoot: string);
    /// <summary>Frees the memory of the start.</summary>
    destructor Destroy; override;
    /// <summary>The folder EurekaLog uses for this account.</summary>
    /// <returns>%APPDATA%\Neos Eureka S.r.l\EurekaLog\Bug Reports.</returns>
    class function DefaultRoot: string;
    /// <summary>What came since Create.</summary>
    /// <returns>One line per entry: file, date, exception class and message, ID and count, start parameters. An entry that only counted up is new too.</returns>
    function NewEntries: TArray<string>;
    /// <summary>The lines for the summary of a run.</summary>
    /// <param name="pNew">The result of NewEntries.</param>
    /// <returns>One line when nothing is new, else a heading and the entries.</returns>
    class function Report(const pNew: TArray<string>): string;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions;

const
  EL_FOLDER = 'Neos Eureka S.r.l\EurekaLog\Bug Reports';
  EL_ENTRY = '(?m)^EurekaLog \d+\.';
  LINE_BREAK = #13#10;
  INDENT = '    ';

constructor TDLBELog.Create(const pRoot: string);
begin
  inherited Create;
  FRoot:= pRoot;
  FKnown:= TDictionary<string, Boolean>.Create;
  for var E: string in Entries do FKnown.AddOrSetValue(E, True);
end;

destructor TDLBELog.Destroy;
begin
  FKnown.Free;
  inherited;
end;

class function TDLBELog.DefaultRoot: string;
begin
  Result:= TPath.Combine(GetEnvironmentVariable('APPDATA'), EL_FOLDER);
end;

{ A program may be writing its report at this moment: the file is opened without a lock, and again when the writer has one. }
function ReadShared(const pFile: string): string;
const
  TRIES = 20;
  RETRY_MS = 50;
begin
  Result:= '';
  for var I: Integer:= 1 to TRIES do
    try
      var S: TFileStream:= TFileStream.Create(pFile, fmOpenRead or fmShareDenyNone);
      try
        var R: TStreamReader:= TStreamReader.Create(S, TEncoding.ANSI, True);
        try
          Exit(R.ReadToEnd);
        finally
          R.Free;
        end;
      finally
        S.Free;
      end;
    except
      on E: EStreamError do Sleep(RETRY_MS);
    end;
end;
{ The value of one numbered line; a long message goes on in the next, indented lines. }
function Field(const pEntry, pNumber: string): string;
begin
  var M: TMatch:= TRegEx.Match(pEntry, '(?m)^  ' + pNumber.Replace('.', '\.') + ' [^:\r\n]*:([^\r\n]*(?:\r?\n {10,}[^\r\n]*)*)');
  Result:= if M.Success then TRegEx.Replace(M.Groups[1].Value, '\s+', ' ').Trim else '';
end;

function TDLBELog.Entries: TArray<string>;
begin
  Result:= nil;
  if not TDirectory.Exists(FRoot) then Exit;
  var Head: TRegEx:= TRegEx.Create(EL_ENTRY);
  for var F: string in TDirectory.GetFiles(FRoot, '*.el', TSearchOption.soAllDirectories) do
  begin
    var Text: string:= ReadShared(F);
    var Heads: TMatchCollection:= Head.Matches(Text);
    for var I: Integer:= 0 to Heads.Count - 1 do
    begin
      var Stop: Integer:= if I < Heads.Count - 1 then Heads[I + 1].Index else Length(Text) + 1;
      var E: string:= Copy(Text, Heads[I].Index, Stop - Heads[I].Index);
      Result:= Result + [Format('%s | %s | %s: %s | ID %s, count %s | %s',
        [TPath.GetFileName(F), Field(E, '2.1'), Field(E, '2.5'), Field(E, '2.6'), Field(E, '2.7'), Field(E, '2.8'), Field(E, '1.4')])];
    end;
  end;
end;

function TDLBELog.NewEntries: TArray<string>;
begin
  Result:= nil;
  for var E: string in Entries do
    if not FKnown.ContainsKey(E) then Result:= Result + [E];
end;

class function TDLBELog.Report(const pNew: TArray<string>): string;
begin
  if Length(pNew) = 0 then Exit('  EurekaLog: no new entry');
  Result:= Format('  EurekaLog: %d NEW ENTR%s (a program of this account died during the run; the result of the run is not changed by it)',
    [Length(pNew), if Length(pNew) = 1 then 'Y' else 'IES']);
  Result:= Result + LINE_BREAK + INDENT + string.Join(LINE_BREAK + INDENT, pNew);
end;

end.
