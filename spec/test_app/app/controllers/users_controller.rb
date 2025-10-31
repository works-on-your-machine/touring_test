class UsersController < ApplicationController
  def new
  end

  def create
    # This is a dummy controller for testing purposes.
    # In a real application, you would create a new user here.
    redirect_to '/', notice: "Welcome, #{params[:email]}"
  end
end
