unit uGroups;

{ A regular expression that finds nothing has no groups: a rule that reads one all the same loses every
  finding of the file. The places marked HIT stand behind a place where nothing is found. }

interface

uses
  System.Classes, System.Variants;

{$  the blank makes this a comment: no directive has a name here }

type
  TPicker = class
  private
    FRow: PVariant;
    FChars: PAnsiChar;
    function RowAt(pAt: Integer): PVariant;
  public
    function IsFree(pAt: Integer): Boolean;
    function EndsHere(pAt: Integer): Boolean;
    function IsNone(const pValue: Variant): Boolean;
    procedure Start;
  end;

implementation

const
  MARK = #0;

function TPicker.RowAt(pAt: Integer): PVariant;
begin
  Result:= FRow;
  Inc(Result, pAt);
end;

function TPicker.IsFree(pAt: Integer): Boolean;
begin
  Result:= RowAt(pAt)^ = Null;
end;

function TPicker.EndsHere(pAt: Integer): Boolean;
begin
  Result:= FChars[pAt] = MARK;
end;

function TPicker.IsNone(const pValue: Variant): Boolean;
begin
  Result:= pValue = Null; // HIT null-compare
end;

procedure TPicker.Start;
begin
  TThread.CreateAnonymousThread( // HIT anonymous-thread-not-started
    procedure
    begin
      FRow:= nil;
    end);
end;

end.
