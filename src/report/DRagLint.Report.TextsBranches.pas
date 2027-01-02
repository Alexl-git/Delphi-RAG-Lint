unit DRagLint.Report.TextsBranches;

{ drag-lint 2.20, translation helper, lane TRANS320: the code a build leaves out. A unit with $IFDEF is read once as this build compiles it,
  and again with the other branches, as often as a branch with a text is left. }

interface

uses
  System.SysUtils;

/// <summary>The unit as other builds see it.</summary>
/// <param name="pRaw">The unit as it is in its file, in UTF-8.</param>
/// <param name="pRead">What this build compiles of it: the same length, the rest is blank.</param>
/// <returns>Versions of the same length, in which other branches stand and the directives are blank; nil when no branch left out holds a quote.</returns>
/// <remarks>Pure. The conditions are not calculated: what stands in pRead was compiled. Two blocks with one condition take the same branch. At most
/// eight versions are given; a text in a branch of many nested blocks can be missing.</remarks>
function OtherBranches(const pRaw, pRead: TBytes): TArray<TBytes>;

implementation

uses
  System.Generics.Collections,
  System.StrUtils;

const
  NONE = -1;
  QUOTE = Ord('''');
  LINE_ENDS = [10, 13];

type
  { From one directive of a block to the next one. }
  TBranch = record
    Start: Integer; { of its directive }
    Body: Integer;
    Stop: Integer;
  end;

  { From $IFDEF to $ENDIF }
  TBlock = class
    Condition: string;
    Branches: TArray<TBranch>;
    Stop: Integer; { behind the last directive; 0 = it is not closed }
  end;

  { Finds the blocks of a unit and writes its versions. }
  TBranchReader = class
  strict private
    FRaw: TBytes;
    FSeen: TArray<Boolean>; { the bytes that stand in a version, the first one is that of this build }
    FIsRead: TArray<Boolean>;
    FBlocks: TObjectList<TBlock>; { in the order they begin }
    FOpen: TStack<TBlock>;
    procedure Directive(pStart, pStop: Integer);
    procedure ReadBlocks;
    function IndexAfter(const pEnd: string; pFrom: Integer): Integer;
    function EndOfText(pFrom: Integer): Integer;
    function HasNewText(const pBranch: TBranch): Boolean;
    function ReadBranch(const pBlock: TBlock): Integer;
    function NewBranch(const pBlock: TBlock): Integer;
  public
    constructor Create(const pRaw, pRead: TBytes);
    destructor Destroy; override;
    function NextVersion(out pVersion: TBytes): Boolean;
  end;

constructor TBranchReader.Create(const pRaw, pRead: TBytes);
begin
  inherited Create;
  FRaw:= pRaw;
  FBlocks:= TObjectList<TBlock>.Create;
  FOpen:= TStack<TBlock>.Create;
  SetLength(FSeen, Length(pRaw));
  for var I:= 0 to High(pRaw) do
    FSeen[I]:= pRaw[I] = pRead[I];
  FIsRead:= Copy(FSeen);
  ReadBlocks;
end;

destructor TBranchReader.Destroy;
begin
  FOpen.Free;
  FBlocks.Free;
  inherited;
end;

{ The place behind pEnd. }
function TBranchReader.IndexAfter(const pEnd: string; pFrom: Integer): Integer;
begin
  Result:= pFrom;
  while Result <= Length(FRaw) - pEnd.Length do
  begin
    var IsHere:= True;
    for var I:= 1 to pEnd.Length do
      IsHere:= IsHere and (FRaw[Result + I - 1] = Ord(pEnd[I]));
    if IsHere then
      Exit(Result + pEnd.Length);
    Inc(Result);
  end;
  Result:= Length(FRaw);
end;

{ pFrom: the first quote. A text ends on its line, one with three quotes does not. }
function TBranchReader.EndOfText(pFrom: Integer): Integer;
const
  THREE = 3;
begin
  var Quotes:= pFrom;
  while (Quotes < Length(FRaw)) and (FRaw[Quotes] = QUOTE) do
    Inc(Quotes);
  if (Quotes - pFrom >= THREE) and Odd(Quotes - pFrom) and (Quotes < Length(FRaw)) and (FRaw[Quotes] in LINE_ENDS) then
    Exit(IndexAfter(DupeString('''', Quotes - pFrom), Quotes));
  Result:= pFrom + 1;
  while (Result < Length(FRaw)) and not (FRaw[Result] in [QUOTE] + LINE_ENDS) do
    Inc(Result);
  Result:= Result + Ord((Result < Length(FRaw)) and (FRaw[Result] = QUOTE));
end;

procedure TBranchReader.Directive(pStart, pStop: Integer);
var
  Branch: TBranch;
begin
  var Words:= UpperCase(TEncoding.UTF8.GetString(FRaw, pStart, pStop - pStart)).Trim(['{', '}', '(', ')', '*', '$', ' ']);
  var Word:= Words.Split([' ', #9, #13, #10, '('])[0];
  Branch.Start:= pStart;
  Branch.Body:= pStop;
  Branch.Stop:= Length(FRaw);
  if MatchStr(Word, ['IF', 'IFDEF', 'IFNDEF', 'IFOPT']) then
  begin
    var Block:= TBlock.Create;
    Block.Condition:= Words;
    Block.Branches:= [Branch];
    FBlocks.Add(Block);
    FOpen.Push(Block);
  end
  else if MatchStr(Word, ['ELSE', 'ELSEIF', 'ENDIF', 'IFEND']) and (FOpen.Count > 0) then
  begin
    var Block:= FOpen.Peek;
    Block.Branches[High(Block.Branches)].Stop:= pStart;
    if MatchStr(Word, ['ELSE', 'ELSEIF']) then
      Block.Branches:= Block.Branches + [Branch]
    else
    begin
      Block.Stop:= pStop;
      FOpen.Pop;
    end;
  end;
end;

procedure TBranchReader.ReadBlocks;

  function IsAt(pAt: Integer; const pWhat: string): Boolean;
  begin
    Result:= pAt + pWhat.Length <= Length(FRaw);
    for var I:= 1 to pWhat.Length do
      Result:= Result and (FRaw[pAt + I - 1] = Ord(pWhat[I]));
  end;

begin
  var I:= 0;
  while I < Length(FRaw) do
  begin
    var Start:= I;
    if FRaw[I] = QUOTE then
      I:= EndOfText(I)
    else if IsAt(I, '//') then
      I:= IndexAfter(#10, I)
    else if FRaw[I] = Ord('{') then
      I:= IndexAfter('}', I)
    else if IsAt(I, '(*') then
      I:= IndexAfter('*)', I)
    else
      Inc(I);
    if IsAt(Start, '{$') or IsAt(Start, '(*$') then
      Directive(Start, I);
  end;
end;

function TBranchReader.HasNewText(const pBranch: TBranch): Boolean;
begin
  Result:= False;
  for var I:= pBranch.Body to pBranch.Stop - 1 do
    if (FRaw[I] = QUOTE) and not FSeen[I] then
      Exit(True);
end;

{ The branch this build compiles. }
function TBranchReader.ReadBranch(const pBlock: TBlock): Integer;
begin
  Result:= NONE;
  for var I:= 0 to High(pBlock.Branches) do
    for var At:= pBlock.Branches[I].Body to pBlock.Branches[I].Stop - 1 do
      if (FRaw[At] > Ord(' ')) and FIsRead[At] then
        Exit(I);
end;

function TBranchReader.NewBranch(const pBlock: TBlock): Integer;
begin
  for var I:= 0 to High(pBlock.Branches) do
    if HasNewText(pBlock.Branches[I]) then
      Exit(I);
  Result:= NONE;
end;

{ False = every text stands in a version already. }
function TBranchReader.NextVersion(out pVersion: TBytes): Boolean;
var
  IsOut: TArray<Boolean>;

  procedure Blank(pFrom, pTo: Integer);
  begin
    for var I:= pFrom to pTo - 1 do
      IsOut[I]:= True;
  end;

begin
  Result:= False;
  var Chosen:= TDictionary<string, Integer>.Create;
  try
    for var Block in FBlocks do
      if (Block.Stop > 0) and not Chosen.ContainsKey(Block.Condition) and (NewBranch(Block) <> NONE) then
        Chosen.Add(Block.Condition, NewBranch(Block));
    SetLength(IsOut, Length(FRaw));
    for var Block in FBlocks do
    begin
      if (Block.Stop = 0) or IsOut[Block.Branches[0].Start] then
        Continue; { in a branch that is not chosen }
      var Which: Integer;
      if not Chosen.TryGetValue(Block.Condition, Which) then
        Which:= ReadBranch(Block);
      for var I:= 0 to High(Block.Branches) do
        Blank(Block.Branches[I].Start, if I = Which then Block.Branches[I].Body else Block.Branches[I].Stop);
      Blank(Block.Branches[High(Block.Branches)].Stop, Block.Stop);
    end;
    pVersion:= Copy(FRaw);
    for var I:= 0 to High(FRaw) do
      if not IsOut[I] then
      begin
        Result:= Result or (FRaw[I] = QUOTE) and not FSeen[I];
        FSeen[I]:= True;
      end
      else if not (FRaw[I] in LINE_ENDS) then
        pVersion[I]:= Ord(' ');
  finally
    Chosen.Free;
  end;
end;

function OtherBranches(const pRaw, pRead: TBytes): TArray<TBytes>;
const
  MOST_VERSIONS = 8;
begin
  Result:= nil;
  if Length(pRaw) <> Length(pRead) then
    Exit;
  var HasText:= False;
  for var I:= 0 to High(pRaw) do
    HasText:= HasText or (pRaw[I] = QUOTE) and (pRead[I] <> QUOTE);
  if not HasText then
    Exit;
  var Reader:= TBranchReader.Create(pRaw, pRead);
  try
    var Version: TBytes;
    while (Length(Result) < MOST_VERSIONS) and Reader.NextVersion(Version) do
      Result:= Result + [Version];
  finally
    Reader.Free;
  end;
end;

end.
