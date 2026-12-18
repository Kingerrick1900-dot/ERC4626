// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "./lib/Core.sol";
import {SovereignCreditEngineV2} from "./SovereignCreditEngineV2.sol";
import {CrownTermsBook} from "./CrownTermsBook.sol";

interface IPassport {
    function creditLimit(address who) external view returns (uint256);
}

/// @title CodeBorrowGateway
/// @notice Agents query terms, prove eligibility, and draw. Pause is checked first.
contract CodeBorrowGateway is Ownable {
    SovereignCreditEngineV2 public immutable engine;
    CrownTermsBook public immutable terms;
    IPassport public immutable passport;
    address public immutable solverGate;

    event AgentDraw(address indexed agent, uint256 principal);

    error Pause();
    error Bad();

    constructor(address engine_, address terms_, address passport_, address solver_, address owner_) Ownable(owner_) {
        engine = SovereignCreditEngineV2(engine_);
        terms = CrownTermsBook(terms_);
        passport = IPassport(passport_);
        solverGate = solver_;
    }

    function quote()
        external
        view
        returns (uint256 capacity, uint256 cash, uint256 drawn, uint256 freeCapacity, bool paused, bool armed)
    {
        (capacity, cash, drawn, freeCapacity) = engine.noteCapacity();
        paused = engine.paused();
        armed = engine.drawsArmed();
    }

    function verifyPassport(address who) external view returns (uint256 limit, bool agent) {
        limit = passport.creditLimit(who);
        agent = engine.agent(who);
    }

    /// @notice Discovery only. Agents call `engine.draw` so the borrower identity is the agent, not this gateway.
    function drawTarget() external view returns (address) {
        return address(engine);
    }
}
