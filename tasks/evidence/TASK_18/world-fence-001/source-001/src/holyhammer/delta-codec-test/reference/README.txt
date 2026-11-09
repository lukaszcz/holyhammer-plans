original-materializer.sml is the exact private V2 materializer function from
A43140287cb2397ea1c3820e8f4218c7d6a853816, hhLearnDelta.sml36983be56ed92ba5.
SHA256bc82ddb25edb97b6e24fbf7f375327a0fff5ff0e38f9ed8b1da50a89eac3d886.
It is a frozen test oracle for original length-only traversal, true rendering,
virtual scratch charges, decimal/work order, failure and retry behavior.
The harness stages it under a private renamed function and adds only ledger/
limit probes to both implementations. No public signature or trust constructor
is exposed. The current renderer must still emit identical bytes, and the new
streaming length must preserve original resource/step/error positions.
Keep this fixture self-contained; no .agent-files or baseline environment is
needed to run the ordinary script in a fresh configured checkout.
