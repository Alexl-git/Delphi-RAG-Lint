unit Kinds;

interface

const
  Slash = {$IFDEF MSWINDOWS} '\'; {$ELSE} '/'; {$ENDIF}
  Break = {$IFDEF MSWINDOWS} 'ab'; {$ELSE} 'c'; {$ENDIF}
  Plain = 'x';

type
  TRawHandle = type Pointer;
  TStyle = class
    constructor Create; virtual;
    constructor Load(const AName: string);
  end;
  TStyleClass = class of TStyle;
  TWords = class
    const Create = 'CREATE';
    const Drop = 'DROP';
  end;
  TOut = class
    class procedure Put(const AText: string); overload; static; // @text
    class procedure Put(AMark: Char); overload; static; // @mark
    class procedure Put(AItem: TObject); overload; static; // @object
    class procedure Put(AKind: TClass); overload; static; // @class
    class procedure Put(AFlag: Boolean); overload; static; // @flag
    class procedure All(const AItems: array of string); overload; static; // @texts
    class procedure All(const AItems: array of Char); overload; static; // @marks
    class procedure Use(AStyle: TStyle); overload; static; // @style
    class procedure Use(AHandle: TRawHandle); overload; static; // @handle
    class procedure Use(const AName: string); overload; static; // @name
  end;
  TNode = class
    function Value: string; virtual;
  end;
  TFlagNode = class(TNode)
    FValue: Boolean;
    function Value: string; override;
    procedure Tell;
  end;

procedure Run;

implementation

class procedure TOut.Put(const AText: string);
begin
  Writeln('text');
end;

class procedure TOut.Put(AMark: Char);
begin
  Writeln('mark');
end;

class procedure TOut.Put(AItem: TObject);
begin
  Writeln('object');
end;

class procedure TOut.Put(AKind: TClass);
begin
  Writeln('class');
end;

class procedure TOut.Put(AFlag: Boolean);
begin
  Writeln('flag');
end;

class procedure TOut.All(const AItems: array of string);
begin
  Writeln('texts');
end;

class procedure TOut.All(const AItems: array of Char);
begin
  Writeln('marks');
end;

class procedure TOut.Use(AStyle: TStyle);
begin
  Writeln('style');
end;

class procedure TOut.Use(AHandle: TRawHandle);
begin
  Writeln('handle');
end;

class procedure TOut.Use(const AName: string);
begin
  Writeln('name');
end;

constructor TStyle.Create;
begin
  inherited Create;
end;

constructor TStyle.Load(const AName: string);
begin
  inherited Create;
end;

function TNode.Value: string;
begin
  Result:= '';
end;

function TFlagNode.Value: string;
begin
  Result:= 'ab';
end;

procedure TFlagNode.Tell;
begin
  TOut.Put(Value); // kind-function-named-as-class
  TOut.Put(Self.Value); // kind-function-of-self
  TOut.Put(FValue); // kind-field
  TOut.Put(Self); // kind-self
  TOut.Put(ClassType); // kind-class-type
end;

procedure Run;
var
  Kind: TStyleClass;
  Text: string;
  Mark: Char;
  Count: Integer;
  Node: TFlagNode;
begin
  Kind:= TStyle;
  Text:= 'xy';
  Mark:= 'a';
  Count:= 1;
  Node:= TFlagNode.Create;
  Node.Tell;
  TOut.All([Slash]); // kind-conditional-constant-list
  TOut.All([Plain]); // kind-constant-list
  TOut.All([Mark, 'a']); // kind-marks
  TOut.All(['a', Mark]); // kind-marks-literal-first
  TOut.All([Mark, 'ab']); // kind-mark-and-text
  TOut.All([Mark, Text]); // kind-mark-and-variable
  TOut.Put(Slash); // kind-conditional-constant
  TOut.Put(Break); // open-kind-conditional-constant
  TOut.Put(if Count > 0 then ' ' else Mark); // kind-choice-literal-and-mark
  TOut.Put(if Count > 0 then ' ' else Char(Count + 32)); // kind-choice-literal-and-cast
  TOut.Put(if Count > 0 then Text[1] else ' '); // kind-choice-character-and-literal
  TOut.Put(if Count > 0 then 'a' else 'b'); // kind-choice-literals
  TOut.Put(if Count > 0 then 'a' else 'bc'); // kind-choice-literal-and-text
  TOut.Put(if Count > 0 then Mark else Text); // kind-choice-mark-and-text
  TOut.Use(Kind.Create); // kind-created-by-reference
  TOut.Use(Kind.Load('x')); // kind-loaded-by-reference
  TOut.Use(TStyle.Create); // kind-created
  TOut.Put(Kind.Create); // kind-created-by-reference-object
  TOut.Put(Kind); // kind-reference
  TOut.Put(TStyle); // kind-class-name
  TOut.Put(TWords.Create); // kind-constant-named-create
  TOut.Put(TWords.Drop); // kind-class-constant
end;

end.
